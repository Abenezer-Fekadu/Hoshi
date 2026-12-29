import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:source_api/source_api.dart';

import '../../core/preferences/preferences.dart';
import '../../core/sources/source_providers.dart';

/// Whether to show what has a mark, such as a bookmark.
enum Want {
  any,
  only,
  without;

  bool allows(bool marked) => switch (this) {
    any => true,
    only => marked,
    without => !marked,
  };
}

enum UnitSort {
  source('As the source has them'),
  number('Number'),
  date('Date'),
  name('Name');

  const UnitSort(this.label);

  final String label;
}

/// How the episodes or chapters of a title are shown. The person sets this for
/// all titles of a type, and for single ones that should be different.
@immutable
class UnitView {
  const UnitView({
    this.finished = Want.any,
    this.bookmarked = Want.any,
    this.downloaded = Want.any,
    this.sort = UnitSort.source,
    this.newestFirst = false,
    this.layout = UnitLayout.list,
    this.names = true,
    this.dates = true,
    this.missing = true,
    this.pictures = true,
  });

  /// What is set for [key], or else for all titles of its type.
  factory UnitView.of(AppPreferences preferences, TitleKey key) =>
      UnitView.forAll(
        preferences,
        key.type,
      )._with(preferences.get(Settings.unitViewOf(key.sourceId, key.entryId)));

  factory UnitView.forAll(AppPreferences preferences, MediaType type) =>
      UnitView(
        newestFirst: preferences.get(Settings.newestFirst(type)),
        layout: preferences.get(Settings.layout(type)),
      )._with(preferences.get(Settings.unitView(type)));

  final Want finished;
  final Want bookmarked;
  final Want downloaded;
  final UnitSort sort;

  /// The other way around.
  final bool newestFirst;
  final UnitLayout layout;

  /// The names that the source gives them, instead of only their number.
  final bool names;
  final bool dates;

  /// Says which numbers the source skips.
  final bool missing;

  /// Of episodes, with what happens in them.
  final bool pictures;

  bool get isFiltered =>
      finished != Want.any || bookmarked != Want.any || downloaded != Want.any;

  /// What the filter leaves, such as "downloaded, not read".
  String filterLabel(MediaType type) => [
    for (final (want, name) in [
      (finished, type == MediaType.manga ? 'read' : 'watched'),
      (bookmarked, 'bookmarked'),
      (downloaded, 'downloaded'),
    ])
      if (want != Want.any) want == Want.only ? name : 'not $name',
  ].join(', ');

  UnitView get unfiltered =>
      copyWith(finished: Want.any, bookmarked: Want.any, downloaded: Want.any);

  UnitView copyWith({
    Want? finished,
    Want? bookmarked,
    Want? downloaded,
    UnitSort? sort,
    bool? newestFirst,
    UnitLayout? layout,
    bool? names,
    bool? dates,
    bool? missing,
    bool? pictures,
  }) => UnitView(
    finished: finished ?? this.finished,
    bookmarked: bookmarked ?? this.bookmarked,
    downloaded: downloaded ?? this.downloaded,
    sort: sort ?? this.sort,
    newestFirst: newestFirst ?? this.newestFirst,
    layout: layout ?? this.layout,
    names: names ?? this.names,
    dates: dates ?? this.dates,
    missing: missing ?? this.missing,
    pictures: pictures ?? this.pictures,
  );

  UnitView _with(String text) {
    if (text.isEmpty) return this;
    try {
      final json = jsonDecode(text) as Map;
      T? named<T extends Enum>(String key, List<T> values) =>
          values.asNameMap()[json[key]];
      bool? on(String key) => json[key] as bool?;
      return copyWith(
        finished: named('finished', Want.values),
        bookmarked: named('bookmarked', Want.values),
        downloaded: named('downloaded', Want.values),
        sort: named('sort', UnitSort.values),
        newestFirst: on('newestFirst'),
        layout: named('layout', UnitLayout.values),
        names: on('names'),
        dates: on('dates'),
        missing: on('missing'),
        pictures: on('pictures'),
      );
    } on Object {
      return this; // Not something this version wrote.
    }
  }

  Map<String, Object> _toJson() => {
    'finished': finished.name,
    'bookmarked': bookmarked.name,
    'downloaded': downloaded.name,
    'sort': sort.name,
    'newestFirst': newestFirst,
    'layout': layout.name,
    'names': names,
    'dates': dates,
    'missing': missing,
    'pictures': pictures,
  };

  /// For one title.
  Future<void> saveFor(TitleKey key, PreferencesNotifier preferences) =>
      preferences.set(
        Settings.unitViewOf(key.sourceId, key.entryId),
        jsonEncode(_toJson()),
      );

  /// For all titles of the type of [key], which has nothing of its own then.
  Future<void> saveForAll(TitleKey key, PreferencesNotifier preferences) async {
    final type = key.type;
    // These two are in the settings as well.
    await preferences.set(Settings.layout(type), layout);
    await preferences.set(Settings.newestFirst(type), newestFirst);
    await preferences.set(
      Settings.unitView(type),
      jsonEncode(
        _toJson()
          ..remove('layout')
          ..remove('newestFirst'),
      ),
    );
    await preferences.set(Settings.unitViewOf(key.sourceId, key.entryId), '');
  }

  @override
  bool operator ==(Object other) =>
      other is UnitView && mapEquals(_toJson(), other._toJson());

  @override
  int get hashCode => Object.hashAll(_toJson().values);
}
