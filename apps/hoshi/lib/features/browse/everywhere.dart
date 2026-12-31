import 'dart:collection';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';

import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/source_match.dart';

/// Some words, looked for in all extensions that have [type], or only in the
/// [pinned] ones.
typedef EverywhereKey = ({String query, MediaType type, bool pinned});

/// How far a search in all extensions is.
class Everywhere {
  const Everywhere({
    this.found = const [],
    this.without = const [],
    this.failed = const [],
    this.total = 0,
  });

  /// Those that have something, in the order in which they answered, so that
  /// nothing moves while somebody looks at it.
  final List<({InstalledExtension source, List<MediaEntry> entries})> found;

  /// Those that answered that they have nothing.
  final List<InstalledExtension> without;
  final List<({InstalledExtension source, Object error})> failed;
  final int total;

  int get answered => found.length + without.length + failed.length;
  bool get isDone => answered == total;
}

/// Whether [title] has every one of the words in [query]. Many sites answer
/// with whatever is a little like it.
bool isClose(String query, String title) {
  List<String> wordsOf(String text) => text
      .toLowerCase()
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((word) => word.isNotEmpty)
      .toList();
  final words = wordsOf(title).join(' ');
  return wordsOf(query).every(words.contains);
}

final everywhereProvider = NotifierProvider.autoDispose
    .family<EverywhereSearch, Everywhere, EverywhereKey>(EverywhereSearch.new);

/// Asks a few extensions at a time. All at once would be a lot of work for a
/// phone with many of them, and the app would stutter.
class EverywhereSearch extends Notifier<Everywhere> {
  EverywhereSearch(this.key);

  static const _atOnce = 4;

  /// One slow site should not hold up the others for long.
  static const _patience = Duration(seconds: 25);

  final EverywhereKey key;

  @override
  Everywhere build() {
    final all =
        ref.watch(sourcesForProvider(key.type)).value ??
        const <InstalledExtension>[];
    final pins = idsIn(
      ref.watch(
        preferencesProvider.select((p) => p.get(Settings.pinnedExtensions)),
      ),
    );
    final sources = [
      for (final source in all)
        if (!key.pinned || pins.contains(source.id)) source,
    ];
    var gone = false;
    ref.onDispose(() => gone = true);
    final waiting = Queue.of(sources);
    Future<void> work() async {
      while (waiting.isNotEmpty && !gone) {
        final source = waiting.removeFirst();
        final next = await _ask(source);
        if (gone) return;
        state = next(state);
      }
    }

    for (var i = 0; i < _atOnce; i++) {
      // Later, as there is no state yet to add to.
      Future.microtask(work);
    }
    return Everywhere(total: sources.length);
  }

  /// What the answer of [source] makes of the state.
  Future<Everywhere Function(Everywhere)> _ask(
    InstalledExtension source,
  ) async {
    try {
      final running = await ref.read(sourceProvider(source.id).future);
      final page = await running
          .search(key.query, key.type, 1)
          .timeout(
            _patience,
            onTimeout: () => throw SourceException(
              '${source.manifest.name} took too long to respond.',
            ),
          );
      return (Everywhere now) => Everywhere(
        total: now.total,
        failed: now.failed,
        found: page.entries.isEmpty
            ? now.found
            : [...now.found, (source: source, entries: page.entries)],
        without: page.entries.isEmpty ? [...now.without, source] : now.without,
      );
    } on Exception catch (error) {
      return (Everywhere now) => Everywhere(
        total: now.total,
        found: now.found,
        without: now.without,
        failed: [...now.failed, (source: source, error: error)],
      );
    }
  }
}
