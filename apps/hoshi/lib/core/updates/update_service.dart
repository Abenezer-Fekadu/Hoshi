import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pub_semver/pub_semver.dart';

import 'release.dart';

/// Carries a message fit to show.
class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The person stopped the download.
class UpdateStopped implements Exception {
  const UpdateStopped();
}

/// Finds versions of the app on GitHub, downloads them and hands them to
/// Android's installer.
class UpdateService {
  UpdateService(
    this._client, {
    Future<Directory> Function()? folder,
    this.formerFolder,
  }) : _folder = folder ?? defaultFolder;

  static final _releases = Uri.https(
    'api.github.com',
    '/repos/Abenezer-Fekadu/Hoshi/releases',
    {'per_page': '100'},
  );
  static const _channel = MethodChannel('hoshi/updates');
  static const _patience = Duration(seconds: 20);

  final http.Client _client;
  final Future<Directory> Function() _folder;

  /// Is emptied when it is met.
  final Future<Directory> Function()? formerFolder;

  static Future<Directory> folderUntil016() async =>
      Directory('${(await getTemporaryDirectory()).path}/updates');

  /// The one folder that `MainActivity` may share with the installer. Android
  /// does not empty it by itself, so that people can install later.
  static Future<Directory> defaultFolder() async =>
      Directory('${(await getApplicationSupportDirectory()).path}/updates');

  /// Every published version, newest first.
  Future<List<Release>> releases() async {
    final http.Response response;
    try {
      response = await _client
          .get(
            _releases,
            headers: {
              'accept': 'application/vnd.github+json',
              'user-agent': 'Hoshi',
            },
          )
          .timeout(_patience);
    } on Exception {
      throw const UpdateException(
        'GitHub could not be reached. Check your connection.',
      );
    }
    if (response.statusCode == 403 || response.statusCode == 429) {
      throw const UpdateException(
        'GitHub is limiting requests from your network. Try again in an hour.',
      );
    }
    try {
      if (response.statusCode != 200) throw const FormatException();
      final list = jsonDecode(utf8.decode(response.bodyBytes)) as List;
      return [for (final json in list) ?Release.parse(json)]
        ..sort((a, b) => b.version.compareTo(a.version));
    } on Object {
      throw const UpdateException('GitHub sent an answer Hoshi cannot read.');
    }
  }

  /// Downloads the package of [release] unless that was done before, and
  /// returns it only if it is exactly the file that was published. What was
  /// interrupted goes on where it stopped. Once [stop] completes, this throws
  /// [UpdateStopped].
  Future<File> download(
    Release release,
    void Function(double progress) onProgress, {
    Future<void>? stop,
  }) async {
    final package = release.package!;
    final folder = await _folder();
    final file = File('${folder.path}/hoshi-${release.version}.apk');
    if (await _isIntact(file, package)) return file;

    // Of exactly this package, or going on would mix two files.
    final partial = File(
      '${file.path}.${package.sha256.padRight(8, '0').substring(0, 8)}.part',
    );
    var stopped = false;
    stop?.whenComplete(() => stopped = true).ignore();
    try {
      await folder.create(recursive: true);
      await for (final other in folder.list()) {
        // Packages of earlier versions, too.
        if (other.path != partial.path) await other.delete(recursive: true);
      }
      var received = await partial.exists() ? await partial.length() : 0;
      if (received >= package.size) received = 0;
      final request = http.AbortableRequest(
        'GET',
        package.url,
        abortTrigger: stop,
      );
      if (received > 0) request.headers['range'] = 'bytes=$received-';
      final response = await _client.send(request).timeout(_patience);
      // Whoever ignores the question sends all of it.
      if (response.statusCode == 200) {
        received = 0;
      } else if (response.statusCode != 206 || received == 0) {
        if (await partial.exists()) await partial.delete();
        throw const UpdateException('The update could not be downloaded.');
      }
      final out = partial.openWrite(
        mode: received == 0 ? FileMode.write : FileMode.append,
      );
      try {
        await for (final bytes in response.stream.timeout(_patience)) {
          if (stopped) throw const UpdateStopped();
          received += bytes.length;
          if (received > package.size) break;
          out.add(bytes);
          onProgress(received / package.size);
          // Keeps the download from outrunning a slow disk.
          if (received % (4 << 20) < bytes.length) await out.flush();
        }
      } finally {
        await out.close();
      }
    } on UpdateException {
      rethrow;
    } on UpdateStopped {
      rethrow;
    } on FileSystemException {
      throw const UpdateException(
        'The update could not be saved. Is there enough free space?',
      );
    } on Exception {
      if (stopped) throw const UpdateStopped();
      throw const UpdateException(
        'The download was interrupted. Check your connection, and it goes on '
        'from here.',
      );
    }
    if (!await _isIntact(partial, package)) {
      await partial.delete();
      throw const UpdateException(
        'The download was damaged. Please try again.',
      );
    }
    return partial.rename(file.path);
  }

  static final _name = RegExp(r'hoshi-(\d+\.\d+\.\d+)\.apk$');

  /// The newest package that was downloaded and is newer than [installed].
  /// Clears away the others. Only complete ones have this name.
  Future<({Version version, File file})?> downloaded(Version installed) async {
    if (await formerFolder?.call() case final former?
        when await former.exists()) {
      await former.delete(recursive: true);
    }
    final folder = await _folder();
    if (!await folder.exists()) return null;
    ({Version version, File file})? newest;
    await for (final file in folder.list()) {
      final name = _name.firstMatch(file.path)?[1];
      if (file is! File || name == null) continue;
      final version = Version.parse(name);
      if (version <= installed || (newest?.version ?? installed) >= version) {
        await file.delete();
        continue;
      }
      await newest?.file.delete();
      newest = (version: version, file: file);
    }
    return newest;
  }

  Future<void> clear() async {
    final folder = await _folder();
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  Future<bool> _isIntact(File file, AppPackage package) async {
    if (!await file.exists() || await file.length() != package.size) {
      return false;
    }
    final digest = await sha256.bind(file.openRead()).first;
    return '$digest' == package.sha256;
  }

  /// Opens Android's installer. It asks the person, and it refuses a package
  /// that was not signed with the same key as this app.
  Future<void> install(File file) async {
    try {
      await _channel.invokeMethod<void>('install', file.path);
    } on PlatformException {
      throw const UpdateException('Android could not open the update.');
    }
  }
}
