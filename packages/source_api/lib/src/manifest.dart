import 'dart:typed_data';

import '../json.dart';
import 'media.dart';

/// Version of the extension contract this build understands. Bump it when an
/// existing extension would stop working, not when something is added.
///
/// An extension that uses something newer still works in an older app, as long
/// as it does not insist on it.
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
    this.isSecret = false,
    this.isPattern = false,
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
      isSecret: json['secret'] == true,
      isPattern: json['format'] == 'regex',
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

  /// A key or a password: hidden while it is typed, and never in a backup.
  ///
  /// Not a [type] of its own, because an app that does not know a type refuses
  /// the whole repository.
  final bool isSecret;

  /// A text that has to be a regular expression.
  final bool isPattern;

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
    SettingType.text =>
      isPattern && !_isRegExp(value)
          ? 'This is not a regular expression'
          : null,
  };

  static bool _isRegExp(String value) {
    try {
      RegExp(value);
      return true;
    } on FormatException {
      return false;
    }
  }

  static bool _isHttpUrl(String value) {
    try {
      parseHttpUri(value, 'url');
      return true;
    } on FormatException {
      return false;
    }
  }
}

/// Who the titles of an extension are for.
enum ContentRating {
  everyone('For everyone', 'For everyone'),
  mixed('Mixed', 'Mixed: most for everyone, some 18+'),
  adult('18+', 'Only for adults');

  const ContentRating(this.label, this.description);

  final String label;
  final String description;
}

/// How well an extension works, as the people who make it say themselves.
enum ExtensionStatus {
  working,

  /// Something the site has does not work, until there is a new version.
  outdated,

  /// It does not work at all.
  broken,

  /// Nobody works on it any more.
  obsolete,
}

/// Describes an extension: who it is, what it offers, what it may contact.
class SourceManifest {
  const SourceManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.apiVersion,
    required this.language,
    this.languages = const [],
    this.changes = const {},
    required this.types,
    required this.hosts,
    this.description,
    this.author,
    this.website,
    this.icon,
    this.image,
    this.imageUrl,
    this.rating,
    this.status = ExtensionStatus.working,
    this.statusNote,
    this.minRequestIntervalMs = 0,
    this.settings = const [],
    this.hasQualities = true,
    required this.raw,
  });

  /// With the address of the [repository] it is from, a picture that is missing
  /// is looked for there.
  factory SourceManifest.fromJson(Object? value, {Uri? repository}) {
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
    final languages = json.strings('languages');
    if (languages.any((code) => code != code.toLowerCase())) {
      throw const FormatException('"languages" must be codes such as "pt-br"');
    }
    final types = json.list('types').map(MediaType.parse).toSet();
    if (types.isEmpty) {
      throw const FormatException('"types" must list anime, manga or both');
    }
    final image = _pictureIn(json['image']);
    return SourceManifest(
      id: id,
      name: json.string('name'),
      version: version,
      apiVersion: apiVersion,
      language: json.string('language'),
      languages: languages,
      changes: {
        for (final MapEntry(:key, :value) in json.stringMap('changes').entries)
          int.tryParse(key) ??
                  (throw const FormatException(
                    '"changes" must be listed by version number',
                  )):
              value,
      },
      types: types,
      hosts: json.strings('hosts').map((h) => h.toLowerCase()).toList(),
      description: json.stringOrNull('description'),
      author: json.stringOrNull('author'),
      website: switch (Uri.tryParse(json.stringOrNull('website') ?? '')) {
        final url? when url.isScheme('https') && url.host.isNotEmpty => url,
        _ => null,
      },
      icon: json.stringOrNull('icon'),
      image: image,
      imageUrl: image == null
          ? repository?.resolve('sources/$id/icon.png')
          : null,
      rating: json['adult'] == true
          ? ContentRating.adult
          : ContentRating.values.asNameMap()[json['content']],
      status:
          ExtensionStatus.values.asNameMap()[json['status']] ??
          ExtensionStatus.working,
      statusNote: json.stringOrNull('statusNote'),
      minRequestIntervalMs: (json.numberOrNull('minRequestIntervalMs') ?? 0)
          .toInt(),
      settings: json.list('settings').map(SourceSetting.fromJson).toList(),
      hasQualities: json['qualities'] != false,
      raw: json,
    );
  }

  final String id;
  final String name;

  /// Goes up by one per release. The app offers an update when it does.
  final int version;
  final int apiVersion;

  /// The language of the site, or "all".
  final String language;

  /// The languages to choose from, as codes such as "en" or "pt-br", when
  /// there are several. "all" stands for not choosing. The app asks for one,
  /// and the extension finds it in its settings under [languageKey].
  final List<String> languages;

  /// What each version brought, in a sentence or two.
  final Map<int, String> changes;
  final Set<MediaType> types;

  /// Hosts the extension may contact: "example.com" or "*.example.com".
  final List<String> hosts;
  final String? description;
  final String? author;

  /// The site for people, when that is not the first of [hosts].
  final Uri? website;

  /// A single character shown on the extension's badge if it has no [image].
  final String? icon;

  /// A small picture, PNG, WebP or JPEG. It comes inside the manifest, as a
  /// `data:` address, so showing it contacts nobody.
  final Uint8List? image;

  /// Where the picture should be when the repository did not put it into its
  /// index. There may be nothing.
  final Uri? imageUrl;

  /// Who the titles are for. Null when the extension does not say.
  final ContentRating? rating;

  /// The page to look at before installing it: what it names itself, or the
  /// first site that it contacts. Null for those without one of their own.
  Uri? get site {
    if (website != null) return website;
    final sites = [
      for (final host in hosts)
        if (host.replaceFirst('*.', '') case final site
            when site.contains('.') && !RegExp(r'^[\d.]+$').hasMatch(site))
          site,
    ];
    final helper = RegExp(r'^(api|cdn|img|images?|static|media)\d*\.');
    final site =
        sites.where((site) => !helper.hasMatch(site)).firstOrNull ??
        sites.firstOrNull;
    return site == null ? null : Uri.https(site);
  }

  /// The app shows those only to people who want them.
  bool get isAdult => rating == ContentRating.adult;

  /// Read from the repository, so that people hear of it without an update.
  final ExtensionStatus status;

  /// What exactly does not work, in a sentence.
  final String? statusNote;
  final int minRequestIntervalMs;
  final List<SourceSetting> settings;

  /// Whether its videos may come in several qualities.
  final bool hasQualities;

  /// The JSON this was read from, kept so it can be stored unchanged.
  final Map<String, Object?> raw;

  bool get isSupported => apiVersion == sourceApiVersion;

  static const languageKey = 'language';

  /// Null for anything else than a small picture: an extension works without.
  static Uint8List? _pictureIn(Object? value) {
    if (value is! String ||
        value.length > 100000 ||
        !RegExp('^data:image/(png|webp|jpeg);base64,').hasMatch(value)) {
      return null;
    }
    try {
      return UriData.parse(value).contentAsBytes();
    } on FormatException {
      return null;
    }
  }

  /// Everything the extension can read from its settings: what the person
  /// [saved], the default of the rest, and the language.
  ///
  /// The language is the saved one, else [preferredLanguage], else English,
  /// else the first one, of those that are offered.
  Map<String, String> settingsWith(
    Map<String, String> saved, {
    String? preferredLanguage,
  }) => {
    for (final s in settings) s.key: s.defaultValue,
    ...saved,
    if (languages.isNotEmpty)
      languageKey: _offered([saved[languageKey], preferredLanguage, 'en']),
  };

  String _offered(List<String?> wanted) {
    for (final code in wanted.nonNulls) {
      final base = code.split('-').first;
      // "pt" is better than nothing for somebody who reads "pt-br".
      for (final match in [code, base]) {
        if (languages.contains(match)) return match;
      }
      for (final offered in languages) {
        if (offered.split('-').first == base) return offered;
      }
    }
    return languages.first;
  }
}
