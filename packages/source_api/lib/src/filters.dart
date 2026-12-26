import '../json.dart';

enum FilterKind {
  /// One of the options.
  one,

  /// Any number of the options.
  many,

  /// Yes, or nothing.
  toggle,

  /// Something to type.
  text,
}

class FilterOption {
  const FilterOption(this.value, this.label);

  /// A bare text stands for both.
  factory FilterOption.fromJson(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return FilterOption(value, value);
    }
    final json = asJson(value, 'option');
    final own = json.string('value');
    return FilterOption(own, json.stringOrNull('label') ?? own);
  }

  final String value;
  final String label;
}

/// A way in which a site can narrow down its titles. The app draws it, and
/// gives what was chosen to the search.
class SourceFilter {
  const SourceFilter({
    required this.key,
    required this.title,
    required this.kind,
    this.options = const [],
    this.canExclude = false,
  });

  factory SourceFilter.fromJson(Object? value) {
    final json = asJson(value, 'filter');
    return SourceFilter(
      key: json.string('key'),
      title: json.string('title'),
      kind:
          FilterKind.values.asNameMap()[json['kind']] ??
          (throw FormatException('unknown kind of filter: ${json['kind']}')),
      options: json.list('options').map(FilterOption.fromJson).toList(),
      canExclude: json['exclude'] == true,
    );
  }

  final String key;
  final String title;
  final FilterKind kind;
  final List<FilterOption> options;

  /// Whether options of [FilterKind.many] can also be ruled out.
  final bool canExclude;

  /// Under which options that were ruled out are given to the extension.
  String get excludeKey => 'not:$key';

  /// There is nothing to choose when a site offers no options today.
  bool get isUsable => switch (kind) {
    FilterKind.one || FilterKind.many => options.isNotEmpty,
    FilterKind.toggle || FilterKind.text => true,
  };
}

/// What somebody chose of the filters of a source. Equal when the same is
/// chosen, in whatever order.
class FilterChoices {
  FilterChoices(Map<String, Iterable<String>> values)
    : values = {
        for (final key in values.keys.toList()..sort())
          if (values[key]!.isNotEmpty)
            key: List.unmodifiable(values[key]!.toSet().toList()..sort()),
      };

  const FilterChoices.none() : values = const {};

  final Map<String, List<String>> values;

  bool get isEmpty => values.isEmpty;

  int get count => values.values.fold(0, (sum, list) => sum + list.length);

  List<String> operator [](String key) => values[key] ?? const [];

  /// The same with [chosen] under [key].
  FilterChoices put(String key, Iterable<String> chosen) =>
      FilterChoices({...values, key: chosen});

  @override
  bool operator ==(Object other) =>
      other is FilterChoices && '$other' == '$this';

  @override
  int get hashCode => toString().hashCode;

  @override
  String toString() => [
    for (final MapEntry(:key, :value) in values.entries)
      '${Uri.encodeComponent(key)}=${value.map(Uri.encodeComponent).join(',')}',
  ].join('&');
}
