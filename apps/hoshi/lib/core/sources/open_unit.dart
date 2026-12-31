import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';

import '../database/database.dart';
import '../downloads/downloads.dart';
import '../library_repository.dart';
import '../preferences/preferences.dart';
import 'episode_facts.dart';
import 'source_providers.dart';

/// An episode or chapter that is about to be shown, and what surrounds it.
class OpenUnit {
  const OpenUnit({
    required this.key,
    required this.details,
    required this.index,
    required this.resumeAt,
    this.skipped = const {},
  });

  final TitleKey key;
  final MediaDetails details;
  final int index;

  /// Where to start: seconds or pages, as in `Progress.position`.
  final int resumeAt;

  /// Ids of units to pass over on the way to the next one.
  final Set<String> skipped;

  /// Another one of the same title, from its beginning.
  OpenUnit at(MediaUnit other) => OpenUnit(
    key: key,
    details: details,
    index: details.units.indexWhere((unit) => unit.id == other.id),
    resumeAt: 0,
    skipped: skipped,
  );

  MediaUnit get unit => details.units[index];

  /// Where it is on the web, or else its title.
  Uri? get webUrl => unit.webUrl ?? addressOf(unit, details) ?? details.webUrl;

  MediaUnit? get previous => index == 0 ? null : details.units[index - 1];
  MediaUnit? get next => details.units
      .skip(index + 1)
      .where((unit) => !skipped.contains(unit.id))
      .firstOrNull;
}

/// Where [unit] is on the web, when its extension does not say but calls things
/// by their address, as most do. The title shows whether it does.
Uri? addressOf(MediaUnit unit, MediaDetails details) {
  final id = unit.id;
  if (id.startsWith('https://') || id.startsWith('http://')) {
    return Uri.tryParse(id);
  }
  final title = details.webUrl;
  if (title == null) return null;
  String plain(String text) =>
      text.endsWith('/') ? text.substring(0, text.length - 1) : text;
  final entry = plain(details.entry.id);
  final page = plain('${title.replace(query: '', fragment: '')}'.split('?')[0]);
  final below = id.startsWith('$entry/') && id.length > entry.length + 1;
  if (entry.isEmpty ||
      !page.endsWith(entry) ||
      !(below || (entry.startsWith('/') && id.startsWith('/')))) {
    return null;
  }
  return Uri.tryParse(page.substring(0, page.length - entry.length) + id);
}

/// What the person does not want to come across after [index].
Set<String> unitsToSkip(
  List<MediaUnit> units,
  int index, {
  required Set<String> finished,
  required bool duplicates,
}) {
  final numbers = {units[index].number};
  return {
    for (final unit in units.skip(index + 1))
      if (finished.contains(unit.id) ||
          (duplicates && unit.number != null && !numbers.add(unit.number)))
        unit.id,
  };
}

/// Where to pick up again. Something finished starts over, unless the person
/// has since gone back into the middle of it.
int resumePosition(UnitProgress saved) =>
    saved.completed && saved.position >= saved.total * .9 ? 0 : saved.position;

typedef OpenUnitKey = ({TitleKey title, String unitId});

final openUnitProvider = FutureProvider.autoDispose
    .family<OpenUnit, OpenUnitKey>((ref, key) async {
      // Read once: progress changes all the time while the unit is open.
      final library = ref.watch(libraryRepositoryProvider);
      final downloads = ref.watch(downloadServiceProvider);
      MediaDetails details;
      try {
        details = await ref.watch(detailsProvider(key.title).future);
      } on SourceException {
        // Without its site, a title is what was downloaded of it.
        final kept = await downloads.details(key.title);
        if (kept == null) rethrow;
        details = kept;
      }
      if (key.title.type == MediaType.anime) {
        final facts = episodeKindsProvider(key.title);
        // Not watched: an answer that comes late would start this over.
        ref.listen(facts, (_, _) {});
        final kinds = await ref
            .read(facts.future)
            .timeout(
              const Duration(seconds: 3),
              onTimeout: () => EpisodeKinds.none,
            )
            .onError<Object>((_, _) => EpisodeKinds.none);
        // Left out altogether, so that a TV and downloads pass over it too.
        details = MediaDetails(
          entry: details.entry,
          units: kinds.pick(
            details.units,
            ref.read(preferencesProvider),
            kept: key.unitId,
          ),
        );
      }
      final index = details.units.indexWhere((unit) => unit.id == key.unitId);
      if (index < 0) {
        throw const SourceException('This is no longer available here.');
      }
      final progress = await library.watchProgress(key.title).first;
      final saved = progress[key.unitId];
      final preferences = ref.read(preferencesProvider);
      return OpenUnit(
        skipped: key.title.type != MediaType.manga
            ? const {}
            : unitsToSkip(
                details.units,
                index,
                finished: {
                  if (preferences.get(Settings.skipFinished))
                    for (final MapEntry(key: id, :value) in progress.entries)
                      if (value.completed) id,
                },
                duplicates: preferences.get(Settings.skipDuplicates),
              ),
        key: key.title,
        details: details,
        index: index,
        resumeAt: saved == null ? 0 : resumePosition(saved),
      );
    });
