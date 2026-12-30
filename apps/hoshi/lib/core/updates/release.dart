import 'dart:ffi' show Abi;

import 'package:flutter/foundation.dart';
import 'package:pub_semver/pub_semver.dart';

/// A published version of the app.
@immutable
class Release {
  const Release({
    required this.version,
    required this.notes,
    required this.page,
    this.publishedAt,
    this.package,
  });

  /// Null for anything that is not a finished version of the app.
  /// [processor] is the kind of processor to find a package for.
  static Release? parse(Object? json, {String? processor}) {
    if (json is! Map || json['draft'] == true || json['prerelease'] == true) {
      return null;
    }
    final version = _version(json['tag_name']);
    final page = _httpsUrl(json['html_url']);
    if (version == null || page == null) return null;
    final assets = json['assets'];
    final notes = json['body'];
    return Release(
      version: version,
      notes: notes is String ? notes.replaceAll('\r\n', '\n').trim() : '',
      page: page,
      publishedAt: DateTime.tryParse('${json['published_at']}'),
      package: assets is List
          ? _packageFor(assets, processor ?? thisProcessor)
          : null,
    );
  }

  /// How Android calls the processors that a version has a package of its own
  /// for. A package that names none of them is for all.
  static const _processors = ['arm64-v8a', 'armeabi-v7a', 'x86_64'];

  static final thisProcessor = switch (Abi.current()) {
    Abi.androidArm64 => 'arm64-v8a',
    Abi.androidArm => 'armeabi-v7a',
    Abi.androidX64 => 'x86_64',
    _ => '',
  };

  /// The small package for [processor], or else the one for all.
  static AppPackage? _packageFor(List<Object?> assets, String processor) {
    AppPackage? forAll;
    for (final json in assets) {
      final package = AppPackage.parse(json);
      if (package == null) continue;
      final name = '${(json! as Map)['name']}';
      final only = _processors.where(name.contains).firstOrNull;
      if (only == null) {
        forAll ??= package;
      } else if (only == processor) {
        return package;
      }
    }
    return forAll;
  }

  final Version version;

  /// What changed, in the simple Markdown of `CHANGELOG.md`.
  final String notes;

  final Uri page;
  final DateTime? publishedAt;

  /// The Android package, when this version has one.
  final AppPackage? package;
}

/// An APK to download.
@immutable
class AppPackage {
  const AppPackage({
    required this.url,
    required this.size,
    required this.sha256,
  });

  /// Null unless it is an APK that can be checked after downloading.
  static AppPackage? parse(Object? json) {
    if (json is! Map || !'${json['name']}'.endsWith('.apk')) return null;
    final url = _httpsUrl(json['browser_download_url']);
    final size = json['size'];
    final digest = RegExp(r'^sha256:([0-9a-f]{64})$')
        .firstMatch('${json['digest']}');
    if (url == null || size is! int || digest == null) return null;
    return AppPackage(url: url, size: size, sha256: digest[1]!);
  }

  final Uri url;
  final int size;
  final String sha256;
}

Version? _version(Object? tag) {
  try {
    final version = Version.parse('$tag'.replaceFirst('v', ''));
    return version.isPreRelease ? null : version;
  } on FormatException {
    return null;
  }
}

Uri? _httpsUrl(Object? value) {
  final url = Uri.tryParse('$value');
  return url != null && url.isScheme('https') ? url : null;
}

/// The releases newer than [after], up to and including [upTo], newest first.
List<Release> releasesBetween(
  List<Release> releases, {
  required Version after,
  Version? upTo,
}) => [
  for (final release in releases)
    if (release.version > after && (upTo == null || release.version <= upTo))
      release,
]..sort((a, b) => b.version.compareTo(a.version));
