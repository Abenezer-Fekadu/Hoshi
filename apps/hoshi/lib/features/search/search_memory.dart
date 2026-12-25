import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/json.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/preferences/preferences.dart';
import 'filter_words.dart';

/// Words and filters together, for one type.
@immutable
class SearchRequest {
  const SearchRequest(
    this.type, {
    this.words = '',
    this.filters = const SearchFilters(),
  });

  final MediaType type;
  final String words;
  final SearchFilters filters;

  /// Whether it asks for anything at all.
  bool get isEmpty =>
      words.isEmpty &&
      filters.count == 0 &&
      filters.order == SearchOrder.relevance;

  /// What to call it in a list of searches.
  String get name {
    final parts = [
      if (words.isNotEmpty) '"$words"',
      for (final part in describe(filters, type)) part.label,
    ];
    if (parts.isEmpty) return filters.order.label;
    return parts.length > 4
        ? '${parts.take(4).join(', ')} and ${parts.length - 4} more'
        : parts.join(', ');
  }

  Map<String, Object?> toJson() => {
    'type': type.name,
    'words': words,
    'filters': filters.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is SearchRequest &&
      other.type == type &&
      other.words == words &&
      other.filters == filters;

  @override
  int get hashCode => Object.hash(type, words, filters);
}

/// The searches in [text], as [writeSearches] wrote them. Those that cannot be
/// read are left out.
List<SearchRequest> readSearches(String text) {
  if (text.isEmpty) return const [];
  try {
    return [
      if (jsonDecode(text) case final List<Object?> list)
        for (final item in list)
          if (item case {
            'type': final String type,
            'words': final String words,
            'filters': final Json filters,
          })
            if (MediaType.values.asNameMap()[type] case final type?)
              SearchRequest(
                type,
                words: words,
                filters: SearchFilters.fromJson(filters),
              ),
    ];
  } on FormatException {
    return const [];
  }
}

String writeSearches(Iterable<SearchRequest> searches) =>
    jsonEncode([for (final search in searches) search.toJson()]);

/// The searches somebody keeps, and the last ones they made.
extension SearchMemory on WidgetRef {
  static const _recentCount = 12;

  List<SearchRequest> searches(TextSetting setting) =>
      readSearches(this.setting(setting));

  void remember(SearchRequest search) {
    final preferences = read(preferencesProvider);
    if (search.isEmpty || preferences.get(Settings.incognito)) return;
    final before = readSearches(preferences.get(Settings.recentSearches));
    change(
      Settings.recentSearches,
      writeSearches(
        [
          search,
          ...before.where((other) => !_replaces(search, other)),
        ].take(_recentCount),
      ),
    ).ignore();
  }

  /// Also when [before] is what was typed on the way to [search].
  static bool _replaces(SearchRequest search, SearchRequest before) =>
      before == search ||
      before.words.isNotEmpty &&
          search.words.startsWith(before.words) &&
          before.filters == search.filters &&
          before.type == search.type;

  void keep(SearchRequest search, {required bool kept}) {
    final before = readSearches(
      read(preferencesProvider).get(Settings.savedSearches),
    ).where((other) => other != search);
    change(
      Settings.savedSearches,
      writeSearches([if (kept) search, ...before]),
    ).ignore();
  }

  void forget(TextSetting setting, SearchRequest search) => change(
    setting,
    writeSearches(
      readSearches(read(preferencesProvider).get(setting))
          .where((other) => other != search),
    ),
  ).ignore();
}
