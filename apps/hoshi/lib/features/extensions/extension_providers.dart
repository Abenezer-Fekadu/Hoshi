import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';

final repositoriesProvider = StreamProvider<List<Repository>>(
  (ref) => ref.watch(extensionServiceProvider).watchRepositories(),
);

final repositoryIndexProvider = FutureProvider.family<RepositoryIndex, String>(
  (ref, url) => ref.watch(extensionServiceProvider).fetchIndex(url),
);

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
