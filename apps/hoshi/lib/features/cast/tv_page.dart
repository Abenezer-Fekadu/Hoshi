import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show VideoServer, VideoStream;

import '../../core/preferences/preferences.dart';
import '../../core/sources/open_unit.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/remote_image.dart';
import 'cast_controller.dart';
import 'tv_sheet.dart';

/// Takes the place of the player while a TV is linked: a remote for it.
class TvPage extends ConsumerStatefulWidget {
  const TvPage({super.key, required this.open});

  final OpenUnit open;

  @override
  ConsumerState<TvPage> createState() => _TvPageState();
}

class _TvPageState extends ConsumerState<TvPage> {
  /// Where the person holds the slider.
  double? _held;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final OpenUnit(:key, :details, :index, :unit) = widget.open;
      final now = ref.read(castProvider);
      final controller = ref.read(castProvider.notifier);
      // This was the player until a moment ago.
      final pending = controller.pending;
      controller.pending = null;
      if (pending != null && pending.key == key) {
        controller
            .play(key, details, pending.index, from: pending.from)
            .ignore();
        return;
      }
      // This page may be the way back to what is playing.
      if (now.key == key && now.unit?.id == unit.id) return;
      controller.play(key, details, index).ignore();
    });
  }

  static String _time(Duration time) {
    final hours = time.inHours;
    String two(int n) => '$n'.padLeft(2, '0');
    final minutes = time.inMinutes % 60, seconds = time.inSeconds % 60;
    return hours > 0
        ? '$hours:${two(minutes)}:${two(seconds)}'
        : '$minutes:${two(seconds)}';
  }

  @override
  Widget build(BuildContext context) {
    final cast = ref.watch(castProvider);
    final controller = ref.read(castProvider.notifier);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final entry = cast.details?.entry ?? widget.open.details.entry;
    final unit = cast.unit ?? widget.open.unit;
    final length = cast.duration.inSeconds.toDouble();
    final position = _held ?? cast.position.inSeconds.toDouble();
    final step = Duration(seconds: ref.setting(Settings.seekStep).round());
    final playlist = controller.playlist;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Back. The TV goes on',
                      icon: const Icon(Icons.expand_more_rounded, size: 30),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: Text(
                        'On ${cast.tv?.name ?? 'the TV'}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Choose the TV or disconnect',
                      icon: const Icon(Icons.cast_connected_rounded),
                      onPressed: () => showTvSheet(context),
                    ),
                  ],
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: AspectRatio(
                      aspectRatio: 2 / 3,
                      child: CoverImage(
                        cover: entry.cover,
                        title: entry.title,
                        radius: 24,
                      ),
                    ),
                  ),
                ),
                Text(
                  unit.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  cast.problem ?? entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: cast.problem == null
                        ? colors.onSurfaceVariant
                        : colors.error,
                  ),
                ),
                const SizedBox(height: 16),
                Slider(
                  max: length == 0 ? 1 : length,
                  value: position.clamp(0, length == 0 ? 1 : length),
                  semanticFormatterCallback: (value) =>
                      _time(Duration(seconds: value.round())),
                  onChanged: length == 0
                      ? null
                      : (value) => setState(() => _held = value),
                  onChangeEnd: (value) {
                    setState(() => _held = null);
                    controller.seek(Duration(seconds: value.round())).ignore();
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_time(Duration(seconds: position.round()))),
                      Text(length == 0 ? '' : _time(cast.duration)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      tooltip: 'Previous episode',
                      iconSize: 32,
                      icon: const Icon(Icons.skip_previous_rounded),
                      onPressed: cast.index == 0 ? null : controller.previous,
                    ),
                    IconButton(
                      tooltip: 'Back ${step.inSeconds} seconds',
                      iconSize: 32,
                      icon: const Icon(Icons.fast_rewind_rounded),
                      onPressed: length == 0
                          ? null
                          : () => controller.seek(cast.position - step),
                    ),
                    SizedBox.square(
                      dimension: 76,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: const CircleBorder(),
                        ),
                        onPressed: cast.isBusy ? null : controller.toggle,
                        child: cast.isBusy
                            ? const CircularProgressIndicator()
                            : Icon(
                                cast.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 42,
                                semanticLabel: cast.isPlaying
                                    ? 'Pause'
                                    : 'Play',
                              ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Forward ${step.inSeconds} seconds',
                      iconSize: 32,
                      icon: const Icon(Icons.fast_forward_rounded),
                      onPressed: length == 0
                          ? null
                          : () => controller.seek(cast.position + step),
                    ),
                    IconButton(
                      tooltip: 'Next episode',
                      iconSize: 32,
                      icon: const Icon(Icons.skip_next_rounded),
                      onPressed: cast.hasNext ? controller.next : null,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const SizedBox(width: 12),
                    const Icon(Icons.volume_up_rounded, size: 20),
                    Expanded(
                      child: Slider(
                        value: (cast.volume ?? 0).clamp(0, 1),
                        semanticFormatterCallback: (value) =>
                            'Volume ${(value * 100).round()} percent',
                        onChanged: cast.volume == null
                            ? null
                            : (value) => controller.setVolume(value).ignore(),
                      ),
                    ),
                    if (playlist != null &&
                        (playlist.servers.length > 1 ||
                            playlist.streams.length > 1))
                      IconButton(
                        tooltip: 'Server and quality',
                        icon: const Icon(Icons.high_quality_rounded),
                        onPressed: () => _chooseVersion(context, ref),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _chooseVersion(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(castProvider.notifier);
    final playlist = controller.playlist!;
    final colors = Theme.of(context).colorScheme;
    ListTile option(String label, {required bool chosen, Object? value}) =>
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: Text(label),
          trailing: chosen
              ? Icon(Icons.check_rounded, color: colors.primary)
              : null,
          onTap: () => Navigator.pop(context, chosen ? null : value),
        );
    final chosen = await showFloatingSheet<Object>(
      context,
      title: 'Server and quality',
      icon: Icons.high_quality_rounded,
      builder: (_) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          if (playlist.servers.length > 1)
            for (final server in playlist.servers)
              option(
                server.label,
                chosen: server == playlist.server,
                value: server,
              ),
          if (playlist.servers.length > 1 && playlist.streams.length > 1)
            const Divider(),
          if (playlist.streams.length > 1)
            for (final stream in playlist.streams)
              option(
                stream.label,
                chosen: stream == playlist.current,
                value: stream,
              ),
        ],
      ),
    );
    if (!mounted) return;
    switch (chosen) {
      case final VideoServer server:
        playlist.chooseServer(server);
        final key = ref.read(castProvider).key!;
        await ref.change(Settings.server(key.sourceId), server.label);
      case final VideoStream stream:
        playlist.quality = stream.label;
      default:
        return;
    }
    await controller.again();
  }
}
