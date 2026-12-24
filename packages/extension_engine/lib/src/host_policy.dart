import 'package:source_api/source_api.dart';

/// Decides which hosts an extension may contact.
class HostPolicy {
  const HostPolicy(this.hosts);

  /// The hosts listed in the manifest, plus the host of every address the
  /// person entered (or accepted) in the extension's settings.
  factory HostPolicy.forManifest(
    SourceManifest manifest,
    Map<String, String> settings,
  ) {
    return HostPolicy({
      ...manifest.hosts,
      for (final setting in manifest.settings)
        if (setting.type == SettingType.url)
          ?_hostOf(settings[setting.key] ?? setting.defaultValue),
    });
  }

  final Set<String> hosts;

  bool allows(Uri uri) {
    if (!uri.isScheme('http') && !uri.isScheme('https')) return false;
    final host = uri.host.toLowerCase();
    return hosts.any(
      (pattern) => pattern.startsWith('*.')
          ? host.endsWith(pattern.substring(1))
          : host == pattern,
    );
  }

  static String? _hostOf(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase();
    return host == null || host.isEmpty ? null : host;
  }
}
