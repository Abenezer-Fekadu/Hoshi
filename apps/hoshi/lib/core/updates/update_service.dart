import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'release.dart';

/// Carries a message fit to show.
class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Finds versions of the app on GitHub, downloads them and hands them to
/// Android's installer.
class UpdateService {
  UpdateService(this._client, {Future<Directory> Function()? folder})
    : _folder = folder ?? _defaultFolder;

  static final _releases = Uri.https(
    'api.github.com',
    '/repos/Abenezer-Fekadu/Hoshi/releases',
    {'per_page': '100'},
  );
  static const _channel = MethodChannel('hoshi/updates');
  static const _patience = Duration(seconds: 20);

  final http.Client _client;
  final Future<Directory> Function() _folder;

  /// The one folder that `MainActivity` may share with the installer.
  static Future<Directory> _defaultFolder() async =>
      Directory('${(await getTemporaryDirectory()).path}/updates');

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
      return list.map(Release.parse).nonNulls.toList()
        ..sort((a, b) => b.version.compareTo(a.version));
    } on Object {
      throw const UpdateException('GitHub sent an answer Hoshi cannot read.');
    }
  }

  /// Downloads the package of [release] unless that was done before, and
  /// returns it only if it is exactly the file that was published.
  Future<File> download(
    Release release,
    void Function(double progress) onProgress,
  ) async {
    final package = release.package!;
    final folder = await _folder();
    final file = File('${folder.path}/hoshi-${release.version}.apk');
    if (await _isIntact(file, package)) return file;

    // Also clears away packages of earlier versions.
    if (await folder.exists()) await folder.delete(recursive: true);
    await folder.create(recursive: true);
    final partial = File('${file.path}.part');
    try {
      final response = await _client
          .send(http.Request('GET', package.url))
          .timeout(_patience);
      if (response.statusCode != 200) {
        throw const UpdateException('The update could not be downloaded.');
      }
      final out = partial.openWrite();
      var received = 0;
      try {
        await for (final bytes in response.stream.timeout(_patience)) {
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
    } on FileSystemException {
      throw const UpdateException(
        'The update could not be saved. Is there enough free space?',
      );
    } on Exception {
      throw const UpdateException(
        'The download was interrupted. Check your connection and try again.',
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
