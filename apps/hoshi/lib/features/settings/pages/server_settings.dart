import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show VideoAudio, languageName;

import '../../../core/preferences/preferences.dart';
import '../../../core/sources/extension_service.dart';
import '../../../core/sources/source_providers.dart';
import '../../../core/sources/video_choice.dart';
import '../../../core/widgets/floating_sheet.dart';
import '../server_order.dart';
import '../settings_widgets.dart';

/// Which servers episodes come from, for all extensions.
class ServerSettings extends ConsumerWidget {
  const ServerSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choice = ref.watch(preferencesProvider.select(_Choice.new)).value;
    final ServerChoice(:known, :languages) = choice;
    final on = [
      for (final server in known)
        if (server.on) server.name,
    ];
    return SettingsPart([
      SettingsSection(
        'Servers',
        [
          LinkRow(
            'Enabled',
            icon: Icons.dns_rounded,
            subtitle: known.isEmpty
                ? 'None met yet'
                : on.length == known.length
                ? 'All ${known.length}'
                : '${on.length} of ${known.length}',
            onTap: () => _arrange(context),
          ),
          LinkRow(
            'Order',
            icon: Icons.format_list_numbered_rounded,
            subtitle: on.isEmpty
                ? 'As each site lists them'
                : '${on.take(4).join(', ')}${on.length > 4 ? '…' : ''}',
            onTap: () => _arrange(context),
          ),
          const PillRow(
            Settings.audio,
            'Look first for',
            {VideoAudio.sub: 'Subtitled', VideoAudio.dub: 'Dubbed'},
            icon: Icons.record_voice_over_rounded,
            width: 96,
          ),
          LinkRow(
            'Languages',
            icon: Icons.translate_rounded,
            subtitle: languages.isEmpty
                ? 'All languages'
                : languages.map(languageName).join(', '),
            onTap: () => showFloatingSheet<void>(
              context,
              title: 'Languages',
              subtitle: 'Servers that do not say theirs are always kept',
              icon: Icons.translate_rounded,
              builder: (_) => const _Languages(),
            ),
          ),
        ],
        note:
            'A server appears here once an episode offered it. One that is '
            'switched off is never tried, neither for playing nor for '
            'downloads. When one does not answer, the next one is tried.',
      ),
    ]);
  }

  void _arrange(BuildContext context) => showFloatingSheet<void>(
    context,
    title: 'Servers',
    subtitle: 'Drag to change the order, switch off the rest',
    icon: Icons.dns_rounded,
    builder: (_) => const _Arrange(),
  );
}

/// Compared by what is stored, so that the page is built again only then.
class _Choice {
  _Choice(AppPreferences preferences)
    : _stored = (
        preferences.get(Settings.servers),
        preferences.get(Settings.serverLanguages),
      ),
      value = ServerChoice.of(preferences);

  final (String, String) _stored;
  final ServerChoice value;

  @override
  bool operator ==(Object other) =>
      other is _Choice && other._stored == _stored;

  @override
  int get hashCode => _stored.hashCode;
}

class _Arrange extends ConsumerWidget {
  const _Arrange();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void save(List<KnownServer> servers) =>
        ref.change(Settings.servers, writeServers(servers)).ignore();
    return ServerOrder(
      readServers(ref.setting(Settings.servers)),
      onChanged: save,
      // Otherwise what was once picked in the player would still go first.
      onMoved: () =>
          ref.read(preferencesProvider.notifier).forgetServerChoices(),
      onReset: () => save(const []),
    );
  }
}

class _Languages extends ConsumerWidget {
  const _Languages();

  static const _common = [
    ...['en', 'ja', 'es', 'pt', 'fr', 'de', 'it', 'pl', 'ru', 'tr'],
    ...['ar', 'hi', 'id', 'vi', 'th', 'ko', 'zh', 'am'],
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref
        .setting(Settings.serverLanguages)
        .split(',')
        .where((code) => code.isNotEmpty)
        .toSet();
    final codes = {
      ..._common,
      ...chosen,
      for (final extension
          in ref.watch(installedExtensionsProvider).value ??
              const <InstalledExtension>[])
        for (final code in extension.manifest.languages)
          if (code != 'all') code.split('-').first,
    };
    void save(Set<String> codes) =>
        ref.change(Settings.serverLanguages, codes.join(',')).ignore();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilterChip(
            label: const Text('All languages'),
            selected: chosen.isEmpty,
            onSelected: (_) => save(const {}),
          ),
          for (final code in codes)
            FilterChip(
              label: Text(languageName(code)),
              selected: chosen.contains(code),
              onSelected: (on) =>
                  save(on ? {...chosen, code} : ({...chosen}..remove(code))),
            ),
        ],
      ),
    );
  }
}
