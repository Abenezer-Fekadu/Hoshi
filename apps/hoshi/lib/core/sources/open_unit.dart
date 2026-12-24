import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';

import '../database/database.dart';
import '../library_repository.dart';
import 'source_providers.dart';

/// An episode or chapter that is about to be shown, and what surrounds it.
class OpenUnit {
  const OpenUnit({
    required this.key,
    required this.details,
    required this.index,
    required this.resumeAt,
  });

  final TitleKey key;
  final MediaDetails details;
  final int index;

  /// Where to start: seconds or pages, as in `Progress.position`.
  final int resumeAt;

  MediaUnit get unit => details.units[index];
  MediaUnit? get previous => index == 0 ? null : details.units[index - 1];
  MediaUnit? get next => details.units.elementAtOrNull(index + 1);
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
      final details = await ref.watch(detailsProvider(key.title).future);
      final index = details.units.indexWhere((unit) => unit.id == key.unitId);
      if (index < 0) {
        throw const SourceException('This is no longer available here.');
      }
      final progress = await library.watchProgress(key.title).first;
      final saved = progress[key.unitId];
      return OpenUnit(
        key: key.title,
        details: details,
        index: index,
        resumeAt: saved == null ? 0 : resumePosition(saved),
      );
    });
