import 'package:extension_engine/extension_engine.dart' show HostPolicy;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:source_api/source_api.dart';

import 'source_providers.dart';

/// A web address, when that is all [text] is.
Uri? webAddress(String text) => RegExp(r'^https?://\S+$').hasMatch(text.trim())
    ? Uri.tryParse(text.trim())
    : null;

final linkFinderProvider = Provider<LinkFinder>(LinkFinder.new);

/// Finds the title that a link from a browser is about.
class LinkFinder {
  LinkFinder(this._ref);

  final Ref _ref;

  /// Asks the extensions that may contact the host of [link], and no others:
  /// an address can say something about a person. Null when none knows it.
  Future<TitleKey?> find(Uri link) async {
    for (final extension in await _get(installedExtensionsProvider.future)) {
      final policy = HostPolicy.forManifest(
        extension.manifest,
        extension.settings,
      );
      if (!extension.enabled || !policy.allows(link)) continue;
      try {
        final source = await _get(sourceProvider(extension.id).future);
        final found = await source.locate(link);
        if (found != null) {
          return (sourceId: extension.id, entryId: found.id, type: found.type);
        }
      } on SourceException catch (error) {
        debugPrint('${extension.id} could not read a link: $error');
      }
    }
    return null;
  }

  /// Providers rest while nobody listens, and then never answer.
  Future<T> _get<T>(ProviderListenable<Future<T>> provider) async {
    final listening = _ref.listen(provider, (_, _) {});
    try {
      return await listening.read();
    } finally {
      listening.close();
    }
  }
}
