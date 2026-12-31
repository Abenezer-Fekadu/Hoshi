import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:source_api/json.dart';
import 'package:source_api/source_api.dart';

/// An extension offered by a repository, not yet downloaded.
class ExtensionListing {
  const ExtensionListing({
    required this.manifest,
    required this.scriptUrl,
    required this.sha256,
  });

  final SourceManifest manifest;
  final Uri scriptUrl;
  final String sha256;
}

class RepositoryIndex {
  const RepositoryIndex({
    required this.url,
    required this.name,
    required this.extensions,
    this.unreadable = const {},
  });

  factory RepositoryIndex.fromJson(Uri url, Object? value) {
    final json = asJson(value, 'index');
    final extensions = [
      for (final item in json.list('extensions')) ?_listing(url, item),
    ];
    return RepositoryIndex(
      url: url,
      name: json.string('name'),
      extensions: extensions,
      unreadable: {
        for (final item in json.list('extensions'))
          if (item case {'manifest': {'id': final String id}}) id,
      }.difference({for (final one in extensions) one.manifest.id}),
    );
  }

  /// Null for one that was made for a newer app or is damaged. The others in the
  /// repository can still be used.
  static ExtensionListing? _listing(Uri url, Object? value) {
    try {
      final item = asJson(value, 'extension');
      return ExtensionListing(
        manifest: SourceManifest.fromJson(item['manifest'], repository: url),
        scriptUrl: url.resolve(item.string('script')),
        sha256: item.string('sha256').toLowerCase(),
      );
    } on FormatException {
      return null;
    }
  }

  final Uri url;
  final String name;
  final List<ExtensionListing> extensions;

  /// The ids of those that this app cannot read.
  final Set<String> unreadable;
}

/// Reads repository indexes and downloads extension scripts from them.
class RepositoryClient {
  RepositoryClient(this._client);

  static const _timeout = Duration(seconds: 20);

  final http.Client _client;

  /// Extensions are code, so they must come over HTTPS. Plain HTTP is accepted
  /// only from this machine or the local network, for development.
  static bool isAcceptableUrl(Uri uri) {
    if (uri.host.isEmpty) return false;
    if (uri.isScheme('https')) return true;
    if (!uri.isScheme('http')) return false;
    return uri.host == 'localhost' ||
        RegExp(
          r'^(127\.\d+\.\d+\.\d+|10\.\d+\.\d+\.\d+|192\.168\.\d+\.\d+'
          r'|172\.(1[6-9]|2\d|3[01])\.\d+\.\d+)$',
        ).hasMatch(uri.host);
  }

  Future<RepositoryIndex> fetchIndex(Uri url) async {
    final body = await _get(url);
    RepositoryIndex read() =>
        RepositoryIndex.fromJson(url, jsonDecode(utf8.decode(body)));
    try {
      // Large ones have thousands of pictures in them. The app would stand
      // still while it reads those.
      return body.length < 50000 ? read() : await Isolate.run(read);
    } on FormatException catch (error) {
      throw SourceException(
        'That address is not a Hoshi extension repository.',
        cause: error.message,
      );
    }
  }

  /// Downloads the script and checks it is exactly what the index promised.
  Future<String> download(ExtensionListing listing) async {
    final body = await _get(listing.scriptUrl);
    if (sha256.convert(body).toString() != listing.sha256) {
      throw SourceException(
        '${listing.manifest.name} was not installed: the download does not '
        'match its repository.',
      );
    }
    return utf8.decode(body);
  }

  Future<List<int>> _get(Uri url) async {
    if (!isAcceptableUrl(url)) {
      throw const SourceException('Repositories must use an https address.');
    }
    try {
      final response = await _client.get(url).timeout(_timeout);
      if (response.statusCode != 200) {
        throw SourceException(
          '${url.host} answered with an error (HTTP ${response.statusCode}).',
        );
      }
      return response.bodyBytes;
    } on TimeoutException catch (error) {
      throw SourceException(
        '${url.host} took too long to respond.',
        cause: error,
      );
    } on http.ClientException catch (error) {
      throw SourceException(
        'Could not reach ${url.host}. Check the address and your connection.',
        cause: error,
      );
    }
  }
}
