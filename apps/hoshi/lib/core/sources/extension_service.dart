import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';

import '../database/database.dart';
import '../providers.dart';

class InstalledExtension {
  InstalledExtension(this.row)
    : manifest = SourceManifest.fromJson(
        jsonDecode(row.manifest),
        repository: Uri.tryParse(row.repositoryUrl),
      );

  /// Part of the app, but shown and chosen like the others.
  InstalledExtension.builtIn(this.manifest)
    : row = Extension(
        id: manifest.id,
        manifest: '',
        script: '',
        repositoryUrl: '',
        enabled: true,
        settings: '{}',
      );

  final Extension row;
  final SourceManifest manifest;

  String get id => row.id;
  bool get enabled => row.enabled;

  /// What the person chose, on top of the extension's defaults.
  Map<String, String> get settings =>
      manifest.settingsWith(_savedSettings(row));

  /// The one it was told to use, of those it offers.
  String? get language =>
      manifest.languages.isEmpty ? null : settings[SourceManifest.languageKey];

  @override
  bool operator ==(Object other) =>
      other is InstalledExtension && other.row == row;

  @override
  int get hashCode => row.hashCode;
}

Map<String, String> _savedSettings(Extension row) =>
    (jsonDecode(row.settings) as Map).cast<String, String>();

final extensionServiceProvider = Provider<ExtensionService>(
  (ref) => ExtensionService(
    ref.watch(databaseProvider),
    RepositoryClient(ref.watch(httpClientProvider)),
  ),
);

/// Adds repositories and installs, updates, configures and removes extensions.
class ExtensionService {
  ExtensionService(this._db, this._client);

  final AppDatabase _db;
  final RepositoryClient _client;

  Stream<List<Repository>> watchRepositories() => (_db.select(
    _db.repositories,
  )..orderBy([(t) => OrderingTerm(expression: t.name)])).watch();

  /// Fetches the index first, so only addresses that work are saved.
  Future<void> addRepository(String address) async {
    final url = Uri.tryParse(address.trim());
    if (url == null || !url.hasScheme) {
      throw const SourceException(
        'Enter a full address, such as https://example.com/index.json.',
      );
    }
    final index = await _client.fetchIndex(url);
    await _db
        .into(_db.repositories)
        .insertOnConflictUpdate(
          RepositoriesCompanion.insert(url: '$url', name: index.name),
        );
  }

  /// Extensions already installed from the repository stay installed.
  Future<void> removeRepository(String url) =>
      (_db.delete(_db.repositories)..where((t) => t.url.equals(url))).go();

  Future<RepositoryIndex> fetchIndex(String url) =>
      _client.fetchIndex(Uri.parse(url));

  Stream<List<InstalledExtension>> watchInstalled() => _db
      .select(_db.extensions)
      .watch()
      .map(
        (rows) =>
            rows.map(InstalledExtension.new).toList()
              ..sort((a, b) => a.manifest.name.compareTo(b.manifest.name)),
      );

  /// Installs [listing], or updates it if it is already there. Settings and
  /// the enabled switch survive an update. It begins with [language], if it
  /// has that and none was chosen before.
  Future<void> install(
    ExtensionListing listing,
    String repositoryUrl, {
    String? language,
  }) async {
    final script = await _client.download(listing);
    final manifest = listing.manifest;
    final before = await (_db.select(
      _db.extensions,
    )..where((t) => t.id.equals(manifest.id))).getSingleOrNull();
    final settings = before == null
        ? const <String, String>{}
        : _savedSettings(before);
    const key = SourceManifest.languageKey;
    final chosen = manifest.languages.isEmpty
        ? null
        : manifest.settingsWith(settings, preferredLanguage: language)[key];
    // Refuse a script that cannot start instead of replacing one that can.
    JsMediaSource.load(manifest: listing.manifest, script: script).dispose();
    await _db
        .into(_db.extensions)
        .insertOnConflictUpdate(
          ExtensionsCompanion.insert(
            id: listing.manifest.id,
            manifest: jsonEncode(listing.manifest.raw),
            script: script,
            repositoryUrl: repositoryUrl,
            settings: Value(jsonEncode({...settings, key: ?chosen})),
          ),
        );
  }

  Future<void> uninstall(String id) =>
      (_db.delete(_db.extensions)..where((t) => t.id.equals(id))).go();

  Future<void> setEnabled(String id, bool enabled) =>
      _write(id, ExtensionsCompanion(enabled: Value(enabled)));

  Future<void> saveSettings(String id, Map<String, String> settings) =>
      _write(id, ExtensionsCompanion(settings: Value(jsonEncode(settings))));

  Future<void> setLanguage(InstalledExtension extension, String language) =>
      saveSettings(extension.id, {
        ..._savedSettings(extension.row),
        SourceManifest.languageKey: language,
      });

  Future<void> _write(String id, ExtensionsCompanion values) =>
      (_db.update(_db.extensions)..where((t) => t.id.equals(id))).write(values);
}
