import 'package:extension_engine/extension_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cache/caches.dart';
import '../preferences/preferences.dart';
import 'source_providers.dart';

/// Which sites the pictures of [id] came from, by what [text] has: a line for
/// each extension, of its id and those sites.
@visibleForTesting
Set<String> sitesIn(String text, String id) => {
  for (final line in text.split('\n'))
    if (line.split(' ') case [final first, ...final sites] when first == id)
      ...sites,
};

/// [text] with [sites] in place of what it had for [id].
@visibleForTesting
String withSites(String text, String id, Set<String> sites) => [
  for (final line in text.split('\n'))
    if (line.isNotEmpty && line.split(' ').first != id) line,
  if (sites.isNotEmpty) [id, ...sites].join(' '),
].join('\n');

final extensionCacheProvider = Provider(ExtensionCache.new);

/// How much one extension keeps on this device.
final extensionCacheUseProvider = FutureProvider.autoDispose
    .family<CacheUse, String>(
      (ref, id) => ref.watch(extensionCacheProvider).measure(id),
    );

/// What is kept of one extension only to be quicker: its pictures.
///
/// They lie together with those of all others, so Hoshi remembers which sites
/// each extension has its pictures from.
class ExtensionCache {
  ExtensionCache(this._ref);

  /// Some sites have a great many servers.
  static const _most = 80;

  final Ref _ref;

  void remember(String id, Iterable<Uri> pictures) {
    final text = _ref.read(preferencesProvider).get(Settings.pictureSites);
    final known = sitesIn(text, id);
    final all = {
      ...known,
      for (final picture in pictures)
        if (picture.host.isNotEmpty) picture.host.toLowerCase(),
    };
    if (all.length == known.length || all.length > _most) return;
    _ref
        .read(preferencesProvider.notifier)
        .set(Settings.pictureSites, withSites(text, id, all));
  }

  Future<HostPolicy> _sites(String id) async {
    final extension = await _ref.read(installedExtensionProvider(id).future);
    return HostPolicy({
      ...sitesIn(_ref.read(preferencesProvider).get(Settings.pictureSites), id),
      if (extension != null)
        ...HostPolicy.forManifest(extension.manifest, extension.settings).hosts,
    });
  }

  Future<CacheUse> measure(String id) async =>
      _ref.read(cachesProvider).measureFrom((await _sites(id)).allows);

  Future<void> clear(String id) async =>
      _ref.read(cachesProvider).clearFrom((await _sites(id)).allows);
}
