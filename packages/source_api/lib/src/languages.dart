/// The name of a language in that language, which is how people look for
/// theirs. Codes that are not known are shown as they are.
String languageName(String code) =>
    _names[code] ??
    switch (code.split('-')) {
      [final base, final region] when _names.containsKey(base) =>
        '${_names[base]} (${region.toUpperCase()})',
      _ => code.toUpperCase(),
    };

/// The languages that extensions can be asked for by default.
Iterable<String> get knownLanguages =>
    _names.keys.where((code) => code != 'all');

const _names = {
  'all': 'Any language',
  'ar': 'العربية',
  'bg': 'Български',
  'bn': 'বাংলা',
  'ca': 'Català',
  'cs': 'Čeština',
  'da': 'Dansk',
  'de': 'Deutsch',
  'el': 'Ελληνικά',
  'en': 'English',
  'es': 'Español',
  'es-419': 'Español (Latinoamérica)',
  'fa': 'فارسی',
  'fi': 'Suomi',
  'fr': 'Français',
  'he': 'עברית',
  'hi': 'हिन्दी',
  'hu': 'Magyar',
  'id': 'Bahasa Indonesia',
  'it': 'Italiano',
  'ja': '日本語',
  'ko': '한국어',
  'ms': 'Bahasa Melayu',
  'nl': 'Nederlands',
  'no': 'Norsk',
  'pl': 'Polski',
  'pt': 'Português',
  'pt-br': 'Português (Brasil)',
  'ro': 'Română',
  'ru': 'Русский',
  'sv': 'Svenska',
  'th': 'ไทย',
  'tr': 'Türkçe',
  'uk': 'Українська',
  'vi': 'Tiếng Việt',
  'zh': '中文',
  'zh-hans': '简体中文',
  'zh-hant': '繁體中文',
};
