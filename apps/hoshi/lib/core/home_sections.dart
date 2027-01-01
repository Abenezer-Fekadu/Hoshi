import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart' show ListStatus;

import 'category_repository.dart';
import 'database/database.dart' show Category;
import 'preferences/preferences.dart';
import 'tracking/my_list.dart';

/// One of the parts of Home, which people can arrange as they like.
@immutable
class HomeSection {
  const HomeSection._(
    this.id,
    this._label,
    this.icon, {
    this.status,
    this.list,
    this.custom,
  });

  HomeSection.status(ListStatus status)
    : this._(status.name, null, Icons.stars_rounded, status: status);

  /// A list of the person's own, kept on this device.
  HomeSection.own(int id, String name)
    : this._('$ownPrefix$id', name, Icons.folder_rounded, list: id);

  /// A list that the person made at the service. Its name may have anything in
  /// it, so that is written in letters that are safe everywhere.
  HomeSection.custom(String name)
    : this._(
        '$customPrefix${base64Url.encode(utf8.encode(name))}',
        name,
        Icons.list_alt_rounded,
        custom: name,
      );

  static const unfinished = HomeSection._(
    'continue',
    'Continue where you left off',
    Icons.play_circle_rounded,
  );
  static const saved = HomeSection._(
    'saved',
    'Saved on this device',
    Icons.bookmark_rounded,
  );

  static const favourites = HomeSection._(
    'favourites',
    'Favourites',
    Icons.favorite_rounded,
  );

  /// What there is to find, for an empty Home above all.
  static const explore = HomeSection._(
    'explore',
    'Trending, new and popular',
    Icons.explore_rounded,
  );

  static const ownPrefix = 'list-';
  static const customPrefix = 'custom-';

  /// What is stored, and used in locations.
  final String id;
  final String? _label;
  final IconData icon;

  /// For the lists of the tracker.
  final ListStatus? status;

  /// For the person's own lists: the number of the category.
  final int? list;

  /// For lists made at the service: the name.
  final String? custom;

  String label(MediaType type) => _label ?? status!.label(type);

  @override
  bool operator ==(Object other) => other is HomeSection && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

typedef HomePart = ({HomeSection section, bool shown});

/// Every part of Home in the person's order, with the hidden ones.
final homePartsProvider = Provider<List<HomePart>>((ref) {
  final preferences = ref.watch(preferencesProvider);
  final own = [
    for (final list
        in ref.watch(categoriesProvider).value ?? const <Category>[])
      HomeSection.own(list.id, list.name),
  ];
  return arrange(preferences.get(Settings.homeParts), [
    HomeSection.unfinished,
    HomeSection.status(ListStatus.current),
    HomeSection.status(ListStatus.repeating),
    ...own,
    HomeSection.saved,
    HomeSection.favourites,
    HomeSection.status(ListStatus.planning),
    HomeSection.status(ListStatus.paused),
    HomeSection.status(ListStatus.completed),
    HomeSection.status(ListStatus.dropped),
    HomeSection.explore,
    // Their titles are in the lists above as well, so they begin switched off.
    for (final name in ref.watch(
      customListsProvider(preferences.get(Settings.mediaType)),
    ))
      HomeSection.custom(name),
  ]);
});

/// Puts [sections] in the [saved] order. One that came later goes behind the
/// one it follows by default, and is shown unless it is a custom one.
List<HomePart> arrange(List<SavedPart> saved, List<HomeSection> sections) {
  final byId = {for (final section in sections) section.id: section};
  final parts = <HomePart>[
    for (final (:id, :shown) in saved)
      if (byId.remove(id) case final section?) (section: section, shown: shown),
  ];
  for (final (index, section) in sections.indexed) {
    if (!byId.containsKey(section.id)) continue;
    final before = index == 0 ? null : sections[index - 1];
    final place = parts.indexWhere((part) => part.section == before) + 1;
    parts.insert(place, (section: section, shown: section.custom == null));
  }
  return parts;
}
