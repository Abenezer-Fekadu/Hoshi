import '../json.dart';
import 'media.dart';

/// Version of the extension contract this build understands. Bump it when an
/// existing extension would stop working, not when something is added.
const sourceApiVersion = 1;

enum SettingType { text, url, toggle, select }

class SettingOption {
  const SettingOption(this.value, this.label);

  final String value;
  final String label;
}

/// A setting an extension declares. The app draws the form and stores values.
class SourceSetting {
  const SourceSetting({
    required this.key,
    required this.type,
    required this.title,
    required this.defaultValue,
    this.description,
    this.options = const [],
  });

  factory SourceSetting.fromJson(Object? value) {
    final json = asJson(value, 'setting');
    final type =
        SettingType.values.asNameMap()[json['type']] ??
        (throw FormatException('unknown setting type: ${json['type']}'));
    return SourceSetting(
      key: json.string('key'),
      type: type,
      title: json.string('title'),
      description: json.stringOrNull('description'),
      defaultValue: '${json['default'] ?? ''}',
      options: [
        for (final option
            in json.list('options').map((o) => asJson(o, 'option')))
          SettingOption(option.string('value'), option.string('label')),
      ],
    );
  }

  final String key;
  final SettingType type;
  final String title;
  final String? description;

  /// Values are stored as strings; a toggle uses "true" and "false".
  final String defaultValue;
  final List<SettingOption> options;

  /// Returns why [value] is not acceptable, or null when it is.
  String? validate(String value) => switch (type) {
    SettingType.url =>
      _isHttpUrl(value)
          ? null
          : 'Enter a full address, such as https://example.com',
    SettingType.toggle =>
      value == 'true' || value == 'false' ? null : 'Must be on or off',
    SettingType.select =>
      options.any((o) => o.value == value) ? null : 'Choose one of the options',
    SettingType.text => null,
  };

  static bool _isHttpUrl(String value) {
    try {
      parseHttpUri(value, 'url');
      return true;
    } on FormatException {
      return false;
    }
  }
}

/// Describes an extension: who it is, what it offers, what it may contact.
class SourceManifest {
  const SourceManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.apiVersion,
    required this.language,
    required this.types,
    required this.hosts,
    this.description,
    this.author,
    this.icon,
    this.minRequestIntervalMs = 0,
    this.settings = const [],
    required this.raw,
  });

  factory SourceManifest.fromJson(Object? value) {
    final json = asJson(value, 'manifest');
    final id = json.string('id');
    if (!RegExp(r'^[a-z0-9]+([._-][a-z0-9]+)*$').hasMatch(id)) {
      throw FormatException(
        '"id" may use lowercase letters, digits and single . _ - separators, '
        'got: $id',
      );
    }
    final version = json['version'];
    final apiVersion = json['apiVersion'];
    if (version is! int || version < 1) {
      throw FormatException('"version" must be a whole number from 1');
    }
    if (apiVersion is! int) {
      throw const FormatException('"apiVersion" must be a whole number');
    }
    final types = json.list('types').map(MediaType.parse).toSet();
    if (types.isEmpty) {
      throw const FormatException('"types" must list anime, manga or both');
    }
    return SourceManifest(
      id: id,
      name: json.string('name'),
      version: version,
      apiVersion: apiVersion,
      language: json.string('language'),
      types: types,
      hosts: json.strings('hosts').map((h) => h.toLowerCase()).toList(),
      description: json.stringOrNull('description'),
      author: json.stringOrNull('author'),
      icon: json.stringOrNull('icon'),
      minRequestIntervalMs: (json.numberOrNull('minRequestIntervalMs') ?? 0)
          .toInt(),
      settings: json.list('settings').map(SourceSetting.fromJson).toList(),
      raw: json,
    );
  }

  final String id;
  final String name;

  /// Goes up by one per release. The app offers an update when it does.
  final int version;
  final int apiVersion;
  final String language;
  final Set<MediaType> types;

  /// Hosts the extension may contact: "example.com" or "*.example.com".
  final List<String> hosts;
  final String? description;
  final String? author;

  /// A single character shown on the extension's badge.
  final String? icon;
  final int minRequestIntervalMs;
  final List<SourceSetting> settings;

  /// The JSON this was read from, kept so it can be stored unchanged.
  final Map<String, Object?> raw;

  bool get isSupported => apiVersion == sourceApiVersion;

  Map<String, String> get defaultSettings => {
    for (final s in settings) s.key: s.defaultValue,
  };
}
