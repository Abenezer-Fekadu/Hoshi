import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/preferences/preferences.dart';
import '../../core/sources/source_providers.dart';
import '../../core/sources/video_choice.dart';
import '../../core/widgets/floating_sheet.dart';
import '../settings/server_order.dart';
import 'language_sheet.dart';

/// Whether there may be something to set about how it plays.
bool hasPlaying(SourceManifest manifest) =>
    manifest.types.contains(MediaType.anime);

/// How the episodes of one extension play, where that should be different from
/// everywhere else. Has only what the extension can do.
class PlayingSettings extends ConsumerWidget {
  const PlayingSettings(this.manifest, {super.key});

  final SourceManifest manifest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = manifest.id;
    final source = ref.watch(sourceProvider(id)).value;
    final hasServers = source is JsMediaSource && source.hasServers;
    if (!manifest.hasQualities && !hasServers) {
      return manifest.settings.isEmpty && manifest.languages.length < 2
          ? const ListTile(title: Text('There is nothing to set'))
          : const SizedBox.shrink();
    }
    final preferences = ref.watch(preferencesProvider);
    final off = kindsOffAt(preferences, id);
    final servers = serversAt(preferences, id);
    final on = [
      for (final server in servers)
        if (server.on) server.name,
    ];
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
          child: Text(
            'Playing',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        if (manifest.hasQualities)
          _OwnChoice('Quality to begin with', Settings.qualityOf(id), {
            for (final quality in VideoQuality.values) quality: quality.label,
          }, general: preferences.get(Settings.videoQuality)),
        if (hasServers) ...[
          _OwnChoice('Look first for', Settings.audioOf(id), {
            for (final kind in VideoAudio.values) kind: kind.label,
          }, general: preferences.get(Settings.audio)),
          ListTile(
            title: const Text('Kinds to use'),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kind in VideoAudio.values)
                    FilterChip(
                      label: Text(kind.label),
                      selected: !off.contains(kind),
                      // One has to be left.
                      onSelected:
                          !off.contains(kind) &&
                              off.length == VideoAudio.values.length - 1
                          ? null
                          : (use) => ref.change(
                              Settings.audioOffAt(id),
                              [
                                for (final other in VideoAudio.values)
                                  if (other == kind
                                      ? !use
                                      : off.contains(other))
                                    other.name,
                              ].join(','),
                            ),
                    ),
                ],
              ),
            ),
          ),
          ListTile(
            title: const Text('Servers'),
            subtitle: Text(
              servers.isEmpty
                  ? 'None met yet. Play an episode first'
                  : on.isEmpty
                  ? 'All are switched off'
                  : on.join(', '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showFloatingSheet<void>(
              context,
              title: 'Servers of ${manifest.name}',
              subtitle: 'Drag to change the order, switch off the rest',
              icon: Icons.dns_rounded,
              builder: (_) => _Servers(id),
            ),
          ),
        ],
      ],
    );
  }
}

/// One of [options], or whatever is set for all extensions.
class _OwnChoice<T extends Enum> extends ConsumerWidget {
  const _OwnChoice(
    this.title,
    this.setting,
    this.options, {
    required this.general,
  });

  final String title;
  final TextSetting setting;
  final Map<T, String> options;
  final T general;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = {
      '': 'As everywhere (${options[general]})',
      for (final MapEntry(:key, :value) in options.entries) key.name: value,
    };
    final current = ref.setting(setting);
    return ListTile(
      title: Text(title),
      subtitle: Text(
        names[current] ?? names['']!,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: const Icon(Icons.expand_more_rounded),
      onTap: () async {
        final chosen = await pickFromList(
          context,
          title: title,
          icon: Icons.play_circle_outline_rounded,
          hint: 'Find an option',
          names: names,
          current: current,
        );
        if (chosen != null) await ref.change(setting, chosen);
      },
    );
  }
}

class _Servers extends ConsumerWidget {
  const _Servers(this.id);

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final own = Settings.serversOf(id);
    return ServerOrder(
      serversAt(ref.watch(preferencesProvider), id),
      onChanged: (servers) => ref.change(own, writeServers(servers)).ignore(),
      // Otherwise what was once picked in the player would still go first.
      onMoved: () => ref.change(Settings.server(id), '').ignore(),
      onReset: () => ref.change(own, '').ignore(),
    );
  }
}
