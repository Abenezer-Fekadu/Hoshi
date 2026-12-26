import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/my_list.dart';

/// Something to begin with, by chance: from what the person planned, or else
/// from what many like and is not on their list yet. Null when nothing is
/// known.
CatalogMedia? pickSurprise(
  Iterable<ListItem> list,
  Iterable<CatalogMedia> popular,
  Random random,
) {
  final planned = [
    for (final item in list)
      if (item.entry.status == ListStatus.planning &&
          (item.media.lastAt(DateTime.now()) ?? 1) > 0)
        item.media,
  ];
  final listed = {for (final item in list) item.media.ids.anilist};
  final from = planned.isNotEmpty
      ? planned
      : [
          for (final media in popular)
            if (!listed.contains(media.ids.anilist)) media,
        ];
  return from.isEmpty ? null : from[random.nextInt(from.length)];
}

final surpriseProvider = Provider<Surprise>(Surprise.new);

class Surprise {
  Surprise(this._ref);

  final Ref _ref;

  /// Opens it. Throws a [TrackerException] when nothing can be found.
  Future<void> open(GoRouter router) async {
    final type = _ref.read(preferencesProvider).get(Settings.mediaType);
    final list =
        await _ref.read(myListProvider(type).future) ?? const <ListItem>[];
    var found = pickSurprise(list, const [], Random());
    if (found == null) {
      final shelves = await _ref.read(shelvesProvider(type).future);
      found = pickSurprise(list, {
        for (final shelf in shelves.values) ...shelf,
      }, Random());
    }
    if (found == null) {
      throw TrackerException(
        type == MediaType.anime
            ? 'No anime to surprise you with was found.'
            : 'No manga to surprise you with was found.',
      );
    }
    router.push(Routes.media(type, found.ids.anilist)).ignore();
  }
}
