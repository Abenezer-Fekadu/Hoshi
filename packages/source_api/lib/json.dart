/// Typed JSON readers shared by packages that parse extension data.
library;

/// Small typed readers for JSON that comes from extensions, which we do not
/// control. Every failure names the field so an extension author can fix it.
typedef Json = Map<String, Object?>;

Json asJson(Object? value, String what) {
  if (value is Map) return value.cast<String, Object?>();
  throw FormatException('$what must be an object, got ${value.runtimeType}');
}

extension JsonReader on Json {
  String string(String key) {
    final value = this[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
    throw FormatException('"$key" must be a non-empty string, got: $value');
  }

  String? stringOrNull(String key) {
    final value = this[key];
    if (value == null) return null;
    if (value is! String) {
      throw FormatException('"$key" must be a string, got: $value');
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  double? numberOrNull(String key) {
    final value = this[key];
    if (value == null) return null;
    if (value is num) return value.toDouble();
    throw FormatException('"$key" must be a number, got: $value');
  }

  List<Object?> list(String key) {
    final value = this[key];
    if (value == null) return const [];
    if (value is List) return value;
    throw FormatException('"$key" must be a list, got: $value');
  }

  List<String> strings(String key) => [
    for (final value in list(key))
      if (value is String)
        value
      else
        throw FormatException('"$key" must contain only strings'),
  ];

  Map<String, String> stringMap(String key) {
    final value = this[key];
    if (value == null) return const {};
    return asJson(value, '"$key"').map((k, v) => MapEntry(k, '$v'));
  }

  /// An absolute http(s) address. Relative ones are the most common mistake in
  /// a scraper, so they are rejected here instead of failing later in the UI.
  Uri httpUri(String key) => parseHttpUri(string(key), key);

  Uri? httpUriOrNull(String key) {
    final value = stringOrNull(key);
    return value == null ? null : parseHttpUri(value, key);
  }
}

Uri parseHttpUri(String value, String key) {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      !(uri.isScheme('http') || uri.isScheme('https')) ||
      uri.host.isEmpty) {
    throw FormatException(
      '"$key" must be an absolute http(s) URL, got: $value',
    );
  }
  return uri;
}
