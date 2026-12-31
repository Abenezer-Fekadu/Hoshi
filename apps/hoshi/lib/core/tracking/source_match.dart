import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../local/local_library.dart';
import '../local/local_source.dart';
import '../preferences/preferences.dart';
import '../sources/extension_service.dart';
import '../sources/source_providers.dart';
import 'catalogue_providers.dart';
import 'links.dart';
import 'title_match.dart';

final _localSource = InstalledExtension.builtIn(localManifest);

/// The extensions that can be asked for anime or manga, and at the end the
/// person's own files, if there are any.
final sourcesForProvider = FutureProvider.autoDispose
    .family<List<InstalledExtension>, MediaType>((ref, type) async {
      final installed = await ref.watch(shownExtensionsProvider(type).future);
      return [
        for (final extension in installed)
          if (extension.enabled) extension,
        if (await ref.watch(
          localLibraryProvider.selectAsync((l) => l.of(type).isNotEmpty),
        ))
          _localSource,
      ];
    });

/// Those that are hidden, and can be asked all the same.
final hiddenSourcesProvider = FutureProvider.autoDispose
    .family<List<InstalledExtension>, MediaType>((ref, type) async {
      final hidden = ref.watch(hiddenExtensionsProvider);
      final installed = await ref.watch(orderedExtensionsProvider(type).future);
      return [
        for (final extension in installed)
          if (extension.enabled && hidden.contains(extension.id)) extension,
      ];
    });

/// The extensions that a search in many of them asks.
final searchSourcesProvider = FutureProvider.autoDispose
    .family<List<InstalledExtension>, ({MediaType type, SearchScope scope})>((
      ref,
      key,
    ) async {
      final (:type, :scope) = key;
      final pins = idsIn(
        ref.watch(
          preferencesProvider.select((p) => p.get(Settings.pinnedExtensions)),
        ),
      );
      final sources = await ref.watch(sourcesForProvider(type).future);
      return switch (scope) {
        SearchScope.all => sources,
        SearchScope.pinned => [
          for (final source in sources)
            if (pins.contains(source.id)) source,
        ],
        SearchScope.titles => ref.watch(titleSourcesProvider(type).future),
        SearchScope.hidden => ref.watch(hiddenSourcesProvider(type).future),
      };
    });

/// Those of them that the page of a title may use. The others are only for
/// looking in directly.
final titleSourcesProvider = FutureProvider.autoDispose
    .family<List<InstalledExtension>, MediaType>((ref, type) async {
      final direct = idsIn(
        ref.watch(
          preferencesProvider.select((p) => p.get(Settings.directExtensions)),
        ),
      );
      final sources = await ref.watch(sourcesForProvider(type).future);
      return [
        for (final source in sources)
          if (!direct.contains(source.id)) source,
      ];
    });

typedef CatalogKey = ({MediaType type, int id});

/// The extension to use for a title: the one chosen for it before, else the
/// person's own files if it is there, else their default, else the first. Null
/// when none is installed.
final chosenSourceProvider = FutureProvider.autoDispose
    .family<InstalledExtension?, CatalogKey>((ref, key) async {
      final preferred = ref.watch(
        preferencesProvider.select((p) => p.get(Settings.source(key.type))),
      );
      final sources = await ref.watch(titleSourcesProvider(key.type).future);
      final links = await ref.watch(linksOfProvider(key).future);
      InstalledExtension? find(String id) =>
          sources.where((source) => source.id == id).firstOrNull;
      for (final link in links) {
        // The files may have been removed since.
        if (link.sourceId == localSourceId &&
            ref.watch(localLibraryProvider).value?.find(link.entryId) == null) {
          continue;
        }
        if (find(link.sourceId) case final source?) return source;
      }
      if (find(localSourceId) case final local?) {
        final match = (media: key, sourceId: localSourceId);
        if (await ref.watch(sourceTitleProvider(match).future) != null) {
          return local;
        }
      }
      return find(preferred) ??
          sources.where((source) => source.id != localSourceId).firstOrNull;
    });

typedef MatchKey = ({CatalogKey media, String sourceId});

/// The title at a source that is the same as a catalogue title. Looks for it
/// the first time and remembers the answer. Null when it was not found.
final sourceTitleProvider = FutureProvider.autoDispose
    .family<TitleKey?, MatchKey>((ref, key) async {
      final links = await ref.watch(linksOfProvider(key.media).future);
      final known = links.where((l) => l.sourceId == key.sourceId).firstOrNull;
      if (known != null) return known.key;

      final CatalogDetails(:media) = await ref.watch(
        catalogDetailsProvider(key.media.id).future,
      );
      final source = await ref.watch(sourceProvider(key.sourceId).future);
      final entry = await findAtSource(source, media.type, media.titles.all);
      if (entry == null) return null;
      final title = (
        sourceId: key.sourceId,
        entryId: entry.id,
        type: entry.type,
      );
      if (!ref.mounted) return title;
      // Two seasons can look alike. One that is taken is left alone, and the
      // person can still choose it.
      final repository = ref.read(linkRepositoryProvider);
      if (await repository.watchLink(title).first != null) return null;
      await repository.set(title, media.ids);
      return title;
    });

/// Another extension that has a title, when the one in [MatchKey] does not.
/// They are asked one after the other. Null when none has it.
final otherSourceProvider = FutureProvider.autoDispose
    .family<InstalledExtension?, MatchKey>((ref, key) async {
      final sources = await ref.watch(
        titleSourcesProvider(key.media.type).future,
      );
      for (final source in sources) {
        if (source.id == key.sourceId || source.id == localSourceId) continue;
        try {
          final match = (media: key.media, sourceId: source.id);
          final title = await ref
              .watch(sourceTitleProvider(match).future)
              .timeout(const Duration(seconds: 30));
          if (title == null) continue;
          final details = await ref
              .watch(detailsProvider(title).future)
              .timeout(const Duration(seconds: 30));
          if (details.units.isNotEmpty) return source;
        } on Exception catch (error) {
          debugPrint('${source.manifest.name} was no help: $error');
        }
      }
      return null;
    });
