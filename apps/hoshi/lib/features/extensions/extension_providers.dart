import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:extension_engine/extension_engine.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';

final repositoriesProvider = StreamProvider<List<Repository>>(
  (ref) => ref.watch(extensionServiceProvider).watchRepositories(),
);

/// What a repository offers. Asked again now and then, to find updates while
/// the app stays open.
final repositoryIndexProvider = FutureProvider.family<RepositoryIndex, String>((
  ref,
  url,
) {
  final timer = Timer(const Duration(hours: 6), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(extensionServiceProvider).fetchIndex(url);
});

/// The language to begin with, as a code such as "pt-br".
final contentLanguageProvider = Provider<String>((ref) {
  final chosen = ref.watch(
    preferencesProvider.select((p) => p.get(Settings.contentLanguage)),
  );
  return chosen.isEmpty
      ? PlatformDispatcher.instance.locale.toLanguageTag().toLowerCase()
      : chosen;
});

/// Newer versions of installed extensions, by extension id.
///
/// An update is accepted only from the repository the extension came from.
/// Otherwise any repository could take over an extension by reusing its id.
final availableUpdatesProvider = Provider<Map<String, ExtensionListing>>((ref) {
  final installed =
      ref.watch(installedExtensionsProvider).value ??
      const <InstalledExtension>[];
  final repositories = {
    for (final repository
        in ref.watch(repositoriesProvider).value ?? const <Repository>[])
      repository.url,
  };
  final updates = <String, ExtensionListing>{};
  for (final extension in installed) {
    final url = extension.row.repositoryUrl;
    if (!repositories.contains(url)) continue;
    final index = ref.watch(repositoryIndexProvider(url)).value;
    for (final listing in index?.extensions ?? const <ExtensionListing>[]) {
      if (listing.manifest.id == extension.id &&
          listing.manifest.version > extension.manifest.version &&
          listing.manifest.isSupported) {
        updates[extension.id] = listing;
      }
    }
  }
  return updates;
});

/// Those of [allNewUpdatesProvider] to tell about. The hidden ones wait where
/// they are.
final newUpdatesProvider = Provider<Map<String, ExtensionListing>>((ref) {
  final hidden = ref.watch(hiddenExtensionsProvider);
  return {
    for (final MapEntry(key: id, value: update)
        in ref.watch(allNewUpdatesProvider).entries)
      if (!hidden.contains(id)) id: update,
  };
});

/// Those of [availableUpdatesProvider] the person has not turned down.
final allNewUpdatesProvider = Provider<Map<String, ExtensionListing>>((ref) {
  final preferences = ref.watch(preferencesProvider);
  return {
    for (final MapEntry(key: id, value: update)
        in ref.watch(availableUpdatesProvider).entries)
      if (preferences.get(Settings.skippedUpdate(id)) !=
          '${update.manifest.version}')
        id: update,
  };
});

Future<void> installUpdate(
  WidgetRef ref,
  InstalledExtension extension,
  ExtensionListing update,
) => ref
    .read(extensionServiceProvider)
    .install(
      update,
      extension.row.repositoryUrl,
      language: ref.read(contentLanguageProvider),
    );

/// Whether an update asks for nothing the person has not agreed to.
bool isQuietUpdate(SourceManifest installed, SourceManifest update) =>
    installed.hosts.toSet().containsAll(update.hosts);

/// Installs updates by itself, when the person wants that. Watched by the
/// app's frame.
final extensionUpdaterProvider = Provider<void>((ref) {
  if (!ref.watch(
    preferencesProvider.select((p) => p.get(Settings.updateExtensions)),
  )) {
    return;
  }
  final updates = ref.watch(allNewUpdatesProvider);
  final installed = ref.watch(installedExtensionsProvider).value ?? const [];
  for (final extension in installed) {
    final update = updates[extension.id];
    if (update != null && isQuietUpdate(extension.manifest, update.manifest)) {
      ref
          .read(extensionServiceProvider)
          .install(
            update,
            extension.row.repositoryUrl,
            language: ref.read(contentLanguageProvider),
          )
          .catchError((Object error) => debugPrint('Not updated: $error'));
    }
  }
});
