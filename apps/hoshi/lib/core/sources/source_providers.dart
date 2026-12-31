import 'package:extension_engine/extension_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';

import '../downloads/downloads.dart';
import '../local/local_library.dart';
import '../local/local_source.dart';
import '../log/app_log.dart';
import '../net/names.dart';
import '../net/offline.dart';
import '../preferences/preferences.dart';
import 'extension_service.dart';
import 'picture_sites.dart';

/// Everything that is installed. See [orderedExtensionsProvider] for the
/// person's order.
final installedExtensionsProvider = StreamProvider<List<InstalledExtension>>((
  ref,
) {
  final order = ref.watch(
    preferencesProvider.select((p) => p.get(Settings.sharedExtensionOrder)),
  );
  return ref
      .watch(extensionServiceProvider)
      .watchInstalled()
      .map((installed) => inOrder(installed, idsIn(order)));
});

/// What is installed for anime or manga, in the person's order for those.
/// The pinned ones come first.
final orderedExtensionsProvider =
    FutureProvider.family<List<InstalledExtension>, MediaType>((
      ref,
      type,
    ) async {
      final order = ref.watch(
        preferencesProvider.select((p) => p.get(Settings.extensionOrder(type))),
      );
      final pinned = idsIn(
        ref.watch(
          preferencesProvider.select((p) => p.get(Settings.pinnedExtensions)),
        ),
      );
      final installed = await ref.watch(installedExtensionsProvider.future);
      final all = inOrder([
        for (final extension in installed)
          if (extension.manifest.types.contains(type)) extension,
      ], idsIn(order));
      return [
        for (final extension in all)
          if (pinned.contains(extension.id)) extension,
        for (final extension in all)
          if (!pinned.contains(extension.id)) extension,
      ];
    });

/// Ids of those that are only shown when somebody asks for them.
final hiddenExtensionsProvider = Provider<List<String>>(
  (ref) => idsIn(
    ref.watch(
      preferencesProvider.select((p) => p.get(Settings.hiddenExtensions)),
    ),
  ),
);

/// Those of [orderedExtensionsProvider] that are not hidden.
final shownExtensionsProvider =
    FutureProvider.family<List<InstalledExtension>, MediaType>((
      ref,
      type,
    ) async {
      final hidden = ref.watch(hiddenExtensionsProvider);
      final all = await ref.watch(orderedExtensionsProvider(type).future);
      return [
        for (final extension in all)
          if (!hidden.contains(extension.id)) extension,
      ];
    });

/// [installed] as [ids] has them. New ones come last.
List<InstalledExtension> inOrder(
  List<InstalledExtension> installed,
  List<String> ids,
) {
  final byId = {for (final extension in installed) extension.id: extension};
  return [for (final id in ids) ?byId.remove(id), ...byId.values];
}

/// One installed extension, or null. Changes only when that extension does.
final installedExtensionProvider =
    FutureProvider.family<InstalledExtension?, String>((ref, id) async {
      final all = await ref.watch(installedExtensionsProvider.future);
      return all.where((extension) => extension.id == id).firstOrNull;
    });

/// The running source for an extension.
///
/// Screens depend on this and [MediaSource] only, so they do not notice that
/// the person's own files are not an extension.
final sourceProvider = FutureProvider.family<MediaSource, String>((
  ref,
  id,
) async {
  if (id == localSourceId) {
    await ref.watch(localLibraryProvider.selectAsync((l) => l.revision));
    return LocalSource(
      () => ref.read(localLibraryProvider).requireValue,
      ref.watch(unpackerProvider),
      ref.watch(localFoldersProvider).passing,
    );
  }
  // Hiding an extension from Browse should not restart it, so watch only what
  // the source is made of.
  final parts = await ref.watch(
    installedExtensionProvider(id).selectAsync(
      (e) => e == null ? null : (e.row.manifest, e.row.script, e.row.settings),
    ),
  );
  final extension = await ref.read(installedExtensionProvider(id).future);
  if (parts == null || extension == null) {
    throw const SourceException(
      'The extension for this title is not installed.',
    );
  }
  final cache = ref.read(extensionCacheProvider);
  final client = LoggingClient(newClient(), name: id);
  final source = JsMediaSource.load(
    manifest: extension.manifest,
    script: extension.row.script,
    settings: extension.settings,
    client: client,
    onLog: (message) => debugPrint('[$id] $message'),
    onPictures: (addresses) => cache.remember(id, addresses),
  );
  ref
    ..onDispose(source.dispose)
    ..onDispose(client.close);
  return source;
});

/// Identifies a title across the app.
typedef TitleKey = ({String sourceId, String entryId, MediaType type});

final detailsProvider = FutureProvider.autoDispose
    .family<MediaDetails, TitleKey>((ref, key) async {
      // Not watched: what is open should not start over when a connection
      // comes and goes.
      if (ref.read(offlineProvider).isOn && key.sourceId != localSourceId) {
        final kept = await ref.read(downloadServiceProvider).details(key);
        if (kept != null) return kept;
        throw const SourceException(offlineMessage);
      }
      final source = await ref.watch(sourceProvider(key.sourceId).future);
      return source.details(key.entryId, key.type);
    });

typedef UnitKey = ({String sourceId, String unitId});

final pagesProvider = FutureProvider.autoDispose
    .family<List<RemoteFile>, UnitKey>((ref, key) async {
      final kept = await ref.read(downloadServiceProvider).pages(key);
      if (kept != null) return kept;
      final source = await ref.watch(sourceProvider(key.sourceId).future);
      final pages = await source.pages(key.unitId);
      if (pages.isEmpty) {
        throw const SourceException('This chapter has no pages.');
      }
      return pages;
    });
