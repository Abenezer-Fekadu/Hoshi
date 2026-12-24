import 'dart:io';

/// The cookies of one extension, kept until it is closed. Each goes back only
/// to the site that set it.
class CookieJar {
  final _cookies = <(String domain, String path, String name), _Kept>{};

  void save(Uri from, Iterable<String> setCookieHeaders) {
    for (final header in setCookieHeaders) {
      final Cookie cookie;
      try {
        cookie = Cookie.fromSetCookieValue(header);
      } on Exception {
        continue; // A browser ignores what it cannot read, too.
      }
      final host = from.host.toLowerCase();
      final wide = cookie.domain?.toLowerCase().replaceFirst(
        RegExp(r'^\.'),
        '',
      );
      final shared = wide != null && wide.isNotEmpty && wide != host;
      // A site may share a cookie with its own subdomains, not with others.
      if (shared && !(wide.contains('.') && host.endsWith('.$wide'))) continue;
      final path = cookie.path?.startsWith('/') ?? false ? cookie.path! : '/';
      final domain = shared ? wide : host;
      final key = (domain, path, cookie.name);
      final age = cookie.maxAge;
      final until = age == null
          ? cookie.expires
          : DateTime.now().add(Duration(seconds: age));
      if (until != null && !until.isAfter(DateTime.now())) {
        _cookies.remove(key);
      } else {
        _cookies[key] = (
          value: cookie.value,
          until: until,
          secure: cookie.secure,
          subdomains: wide != null && wide.isNotEmpty,
        );
      }
    }
  }

  /// The value of the Cookie header for [uri], or null.
  String? headerFor(Uri uri) {
    final host = uri.host.toLowerCase();
    final now = DateTime.now();
    _cookies.removeWhere((_, kept) => !(kept.until?.isAfter(now) ?? true));
    final fitting = [
      for (final MapEntry(key: (domain, path, name), value: kept)
          in _cookies.entries)
        if ((host == domain ||
                (kept.subdomains && host.endsWith('.$domain'))) &&
            _isUnder(uri.path, path) &&
            (!kept.secure || uri.isScheme('https')))
          '$name=${kept.value}',
    ];
    return fitting.isEmpty ? null : fitting.join('; ');
  }

  static bool _isUnder(String path, String folder) =>
      folder == '/' ||
      path == folder ||
      path.startsWith(folder.endsWith('/') ? folder : '$folder/');
}

typedef _Kept = ({String value, DateTime? until, bool secure, bool subdomains});
