import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../preferences/preferences.dart';
import 'accounts.dart';

final catalogueProvider = Provider<Catalogue>(
  (ref) => ref.watch(anilistProvider),
);

/// The name of a title in the language the person prefers.
final titleOfProvider = Provider<String Function(CatalogMedia media)>((ref) {
  final language = ref.watch(
    preferencesProvider.select((p) => p.get(Settings.titleLanguage)),
  );
  return (media) => media.titles.of(language);
});

final shelvesProvider = FutureProvider.autoDispose
    .family<Map<Shelf, List<CatalogMedia>>, MediaType>((ref, type) async {
      final shelves = await ref.watch(catalogueProvider).shelves(type);
      ref.keepFor(const Duration(minutes: 30));
      return shelves;
    });

final catalogDetailsProvider = FutureProvider.autoDispose
    .family<CatalogDetails, int>((ref, id) async {
      final details = await ref.watch(catalogueProvider).details(id);
      ref.keepFor(const Duration(minutes: 10));
      return details;
    });

/// Every theme that can be searched for.
final tagsProvider = FutureProvider.autoDispose<List<TagInfo>>((ref) async {
  final tags = await ref.watch(catalogueProvider).tags();
  ref.keepFor(const Duration(hours: 6));
  return tags;
});

typedef PersonKey = ({PersonKind kind, int id});

final personProvider = FutureProvider.autoDispose
    .family<PersonDetails, PersonKey>((ref, key) async {
      final person = await ref
          .watch(catalogueProvider)
          .person(key.kind, key.id);
      ref.keepFor(const Duration(minutes: 10));
      return person;
    });

extension KeepFor on Ref {
  /// Going back and forth between pages should not ask the same thing again.
  void keepFor(Duration duration) {
    final link = keepAlive();
    final timer = Timer(duration, link.close);
    onDispose(timer.cancel);
  }
}
