import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_player/lumen_player.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart'
    show defaultEnterNativeFullscreen, defaultExitNativeFullscreen;
import 'package:source_api/source_api.dart';

import '../../app/theme.dart';
import '../../core/cast/tv.dart';
import '../../core/downloads/downloads.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/providers.dart';
import '../../core/sources/open_unit.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_shortcuts.dart';
import '../cast/cast_controller.dart';
import '../cast/tv_page.dart';
import '../cast/tv_sheet.dart';
import 'desktop_engine.dart';
import 'episode_playlist.dart';

/// Plays the episodes of a title with Lumen Player.
class PlayerPage extends ConsumerWidget {
  const PlayerPage({super.key, required this.titleKey, required this.unitId});

  final TitleKey titleKey;

  /// The episode to begin with.
  final String unitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openUnitProvider((title: titleKey, unitId: unitId)));
    final (onTv, lost) = ref.watch(
      castProvider.select((cast) => (cast.tv != null, cast.lost)),
    );
    return Theme(
      data: buildTheme(
        Brightness.dark,
        ref.setting(Settings.accent),
        look: ref.setting(Settings.look),
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: open.hasValue ? null : AppBar(backgroundColor: Colors.black),
        body: AsyncView(
          value: open,
          data: (open) => onTv
              ? TvPage(open: open)
              : lost != null
              ? _Lost(lost)
              : _Player(open: open, index: _indexFrom(ref, open)),
          onRetry: () => ref
            ..invalidate(sourceProvider(titleKey.sourceId))
            ..invalidate(detailsProvider(titleKey)),
        ),
      ),
    );
  }
}

/// Asks before the sound begins on this device.
class _Lost extends ConsumerWidget {
  const _Lost(this.tv);

  final Tv tv;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SafeArea(
    child: Stack(
      children: [
        const BackButton(),
        MessageView(
          icon: Icons.tv_off_rounded,
          title: '${tv.name} is gone',
          message: 'It was switched off, or the connection broke.',
          action: Wrap(
            spacing: 12,
            children: [
              FilledButton(
                onPressed: ref.read(castProvider.notifier).acceptLoss,
                child: const Text('Play here'),
              ),
              OutlinedButton(
                onPressed: () => showTvSheet(context),
                child: const Text('Find it again'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The TV may have gone on to a later episode in the meantime.
int _indexFrom(WidgetRef ref, OpenUnit open) {
  final last = ref.read(castProvider.notifier).takeLast();
  return last != null && last.key == open.key ? last.index : open.index;
}

class _Player extends ConsumerStatefulWidget {
  const _Player({required this.open, required this.index});

  final OpenUnit open;

  /// The episode to begin with.
  final int index;

  @override
  ConsumerState<_Player> createState() => _PlayerState();
}

class _PlayerState extends ConsumerState<_Player> {
  // Kept because `ref` cannot be used in dispose, where progress is saved last.
  late final LibraryRepository _library = ref.read(libraryRepositoryProvider);

  late final _downloads = ref.read(downloadServiceProvider);
  late final _watchedAt = ref.read(preferencesProvider).get(Settings.watchedAt);

  late final _playlist = EpisodePlaylist.forTitle(
    ref.read,
    widget.open.key,
    widget.open.details,
  );

  late final _serverSetting = Settings.server(widget.open.key.sourceId);

  late final LumenController _lumen;
  var _fullscreen = false;

  @override
  void initState() {
    super.initState();
    _lumen = LumenController(
      config: _config(),
      storage: PlayerStorage(ref.read(databaseProvider)),
      transformItem: _prepare,
      onProgress: _save,
      onEnded: (item) =>
          _save(item, _lumen.duration, _lumen.duration, finished: true),
      subtitleProvider: PublicSubtitles(),
    )..addListener(_noteStatus);
    _lumen.marker.addListener(_skip);
    final speed = ref.read(preferencesProvider).get(Settings.speed);
    if (speed != 1) unawaited(_lumen.setRate(speed));
    unawaited(_lumen.openAll(_playlist.items, index: widget.index));
  }

  @override
  void dispose() {
    if (_fullscreen) unawaited(defaultExitNativeFullscreen());
    _lumen
      ..removeListener(_noteStatus)
      ..marker.removeListener(_skip)
      ..dispose();
    unawaited(_downloads.tidy());
    super.dispose();
  }

  /// Lumen in Hoshi's colours, leaving progress and history to the library.
  LumenConfig _config({String? problem}) {
    final preferences = ref.read(preferencesProvider);
    final swipe = preferences.get(Settings.swipeControls);
    final subtitles = preferences.get(Settings.subtitleStyle);
    final colors = buildTheme(
      Brightness.dark,
      preferences.get(Settings.accent),
      look: preferences.get(Settings.look),
    ).colorScheme;
    return LumenConfig(
      autoplay: true,
      autoNext: preferences.get(Settings.autoplayNext),
      seekStep: preferences.get(Settings.seekStep).round(),
      longPressRate: preferences.get(Settings.holdSpeed),
      doubleTapSeek: preferences.get(Settings.doubleTapSeek),
      swipeBrightness: swipe,
      swipeVolume: swipe,
      background: preferences.get(Settings.playInBackground),
      incognito: preferences.isPrivate(widget.open.key.sourceId),
      rememberPosition: false,
      rememberHistory: false,
      // On computers the button is ours, because it has to resize the window.
      controls: LumenControls(fullscreen: Platform.isAndroid || Platform.isIOS),
      theme: LumenTheme(
        accent: colors.primary,
        onAccent: colors.onPrimary,
        foreground: colors.onSurface,
        surface: colors.surfaceContainer,
        radius: 20,
        fontFamily: 'Manrope',
        cueFont: 'Manrope',
        cueBold: true,
        cueBackground: subtitles == SubtitleStyle.box
            ? const Color(0xB3000000)
            : Colors.transparent,
        cueEdge: switch (subtitles) {
          SubtitleStyle.outline => CueEdge.outline,
          SubtitleStyle.shadow => CueEdge.shadow,
          SubtitleStyle.box => CueEdge.none,
        },
      ),
      labels: {
        // An extension explains what went wrong better than a general message.
        if (problem != null)
          for (final kind in LumenError.values) 'error.${kind.name}': problem,
      },
    );
  }

  Future<MediaItem> _prepare(MediaItem item) async {
    if (item.ref != _lastUnit) {
      _lastPosition = null;
      _skipped.clear();
    }
    _lastUnit = item.ref;
    try {
      final wanted = _playlist.serverLabel;
      final prepared = await _playlist.prepare(item);
      if (_playlist.server case final server? when mounted) {
        final missed = _playlist.failed.where((s) => s.label == wanted);
        if (missed.isNotEmpty) {
          showMessage(
            context,
            '${missed.first.name} did not answer. Playing from ${server.name}',
          );
        }
      }
      if (mounted) _lumen.config = _config();
      unawaited(
        _downloads.addAhead(
          widget.open.key,
          widget.open.details,
          _playlist.unitOf(item),
        ),
      );
      return prepared;
    } on SourceException catch (error) {
      if (mounted) _lumen.config = _config(problem: error.message);
      rethrow;
    }
  }

  void _save(
    MediaItem item,
    Duration position,
    Duration duration, {
    bool finished = false,
  }) {
    if (item.ref == _lastUnit) _lastPosition = position;
    unawaited(
      _library.saveProgress(
        key: widget.open.key,
        entry: widget.open.details.entry,
        unit: _playlist.unitOf(item),
        position: position.inSeconds,
        total: duration.inSeconds,
        completed: finished || position >= duration * _watchedAt,
      ),
    );
  }

  /// Whether the viewer wants to miss parts like [kind].
  bool _isSkipped(MarkerKind kind) =>
      ref.read(preferencesProvider).get(switch (kind) {
        MarkerKind.intro => Settings.skipOpenings,
        MarkerKind.credits => Settings.skipEndings,
        MarkerKind.recap => Settings.skipRecaps,
      });

  /// The parts that were skipped, so that going back into one works.
  final _skipped = <Duration>{};

  /// Lumen itself skips either everything or nothing.
  void _skip() {
    final part = _lumen.marker.value;
    if (part == null || _lumen.autoSkip || !_isSkipped(part.kind)) return;
    // Measured in another version of the episode, it may be off. The button
    // is there all the same.
    final measured = _playlist.partsNow
        .where((p) => p.start == part.start)
        .firstOrNull;
    if (measured != null && !measured.fits(_lumen.duration)) return;
    if (!_lumen.started || !_skipped.add(part.start)) return;
    scheduleMicrotask(() {
      if (!mounted || _lumen.marker.value != part) return;
      _lumen.skipMarker();
      showMessage(context, switch (part.kind) {
        MarkerKind.intro => 'Skipped the opening',
        MarkerKind.credits => 'Skipped the ending',
        MarkerKind.recap => 'Skipped the recap',
      }, duration: const Duration(seconds: 2));
    });
  }

  void _noteStatus() {
    if (_lumen.status == LumenStatus.ready && _lumen.started) {
      // Subtitles being changed or turned off count for the next episode.
      _playlist.subtitles = (label: _lumen.textTrack?.label);
    } else if (_lumen.status == LumenStatus.error) {
      final broken = _playlist.server?.name;
      if (!_playlist.giveUpOnServer()) return;
      // Not while the player is still telling everybody about the error.
      scheduleMicrotask(() {
        if (!mounted) return;
        showMessage(context, '$broken does not work. Trying another server');
        _reopen();
      });
    }
  }

  /// Where the video was before it was changed or stopped working. Null for an
  /// episode that has not begun.
  Duration? _lastPosition;
  Object? _lastUnit;

  /// Carries on from the same place with what was chosen.
  void _reopen() => unawaited(
    _lumen.openAll(
      _playlist.items,
      index: _lumen.index,
      startTime: _lastPosition,
    ),
  );

  void _setQuality(VideoStream stream) {
    _lastPosition = _lumen.video?.value.position ?? _lastPosition;
    _playlist.quality = stream.label;
    _reopen();
  }

  void _setServer(VideoServer server) {
    _lastPosition = _lumen.video?.value.position ?? _lastPosition;
    _playlist.chooseServer(server);
    unawaited(
      ref.read(preferencesProvider.notifier).set(_serverSetting, server.label),
    );
    _reopen();
  }

  /// Goes on where the video is here. The page then becomes the remote.
  Future<void> _cast() async {
    if (_lumen.video?.value.isPlaying ?? false) _lumen.toggle();
    final item = _playlist.items[_lumen.index];
    final position = _lumen.video?.value.position ?? Duration.zero;
    if (position > Duration.zero) _save(item, position, _lumen.duration);
    if (_fullscreen) await _toggleFullscreen();
    if (!mounted) return;
    // This page is gone as soon as a TV is linked.
    final cast = ref.read(castProvider.notifier)
      ..pending = (
        key: widget.open.key,
        index: _lumen.index,
        from: position > Duration.zero ? position : null,
      );
    if (await showTvSheet(context) == null) cast.pending = null;
  }

  Future<void> _toggleFullscreen() async {
    setState(() => _fullscreen = !_fullscreen);
    await (_fullscreen
        ? defaultEnterNativeFullscreen()
        : defaultExitNativeFullscreen());
  }

  void _leave() => unawaited(Navigator.of(context).maybePop());

  @override
  Widget build(BuildContext context) {
    final step = Duration(seconds: _lumen.config.seekStep);
    return PageShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): _lumen.toggle,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _lumen.seekBy(-step),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _lumen.seekBy(step),
        const SingleActivator(LogicalKeyboardKey.keyN): _lumen.next,
        if (DesktopEngine.isNeeded)
          const SingleActivator(LogicalKeyboardKey.keyF): _toggleFullscreen,
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            _fullscreen ? _toggleFullscreen() : _leave(),
      },
      // Moving the mouse brings the controls back.
      child: MouseRegion(
        onHover: (_) => _lumen.poke(),
        child: LumenPlayer(
          controller: _lumen,
          fullPage: true,
          onClose: _leave,
          bottomActions: [
            LumenButton(
              _lumen,
              icon: Icons.cast_rounded,
              label: 'Play on a TV',
              onPressed: _cast,
            ),
            _VersionButton(
              controller: _lumen,
              playlist: _playlist,
              onServer: _setServer,
              onQuality: _setQuality,
            ),
            if (DesktopEngine.isNeeded)
              LumenButton(
                _lumen,
                icon: _fullscreen
                    ? Icons.fullscreen_exit_rounded
                    : Icons.fullscreen_rounded,
                label: _fullscreen ? 'Exit full screen (F)' : 'Full screen (F)',
                onPressed: _toggleFullscreen,
              ),
          ],
        ),
      ),
    );
  }
}

/// Lumen lists the qualities inside one stream. Sites often offer separate
/// links and several servers instead, and this switches between those.
class _VersionButton extends StatelessWidget {
  const _VersionButton({
    required this.controller,
    required this.playlist,
    required this.onServer,
    required this.onQuality,
  });

  final LumenController controller;
  final EpisodePlaylist playlist;
  final ValueChanged<VideoServer> onServer;
  final ValueChanged<VideoStream> onQuality;

  @override
  Widget build(BuildContext context) {
    final EpisodePlaylist(:servers, :server, :streams, :current) = playlist;
    if (servers.length < 2 && streams.length < 2) {
      return const SizedBox.shrink();
    }
    return MenuAnchor(
      onOpen: () => controller.hold('version', true),
      onClose: () => controller.hold('version', false),
      menuChildren: [
        if (servers.length > 1) ...[
          const _MenuTitle('Server'),
          for (final option in servers)
            _option(
              context,
              option.label,
              note: playlist.failed.contains(option) ? 'Did not work' : null,
              chosen: option == server,
              onPressed: () => onServer(option),
            ),
        ],
        if (servers.length > 1 && streams.length > 1) const Divider(height: 9),
        if (streams.length > 1) ...[
          const _MenuTitle('Quality'),
          for (final option in streams)
            _option(
              context,
              option.label,
              chosen: option == current,
              onPressed: () => onQuality(option),
            ),
        ],
      ],
      builder: (context, menu, _) => LumenButton(
        controller,
        icon: Icons.high_quality_rounded,
        label: servers.length > 1
            ? 'Server and quality'
            : 'Quality: ${current?.label}',
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }

  Widget _option(
    BuildContext context,
    String label, {
    required bool chosen,
    required VoidCallback onPressed,
    String? note,
  }) {
    final accent = Theme.of(context).colorScheme.primary;
    return MenuItemButton(
      leadingIcon: Icon(
        Icons.check_rounded,
        color: chosen ? accent : Colors.transparent,
      ),
      trailingIcon: note == null ? null : Text(note),
      onPressed: chosen ? () {} : onPressed,
      child: Text(label, style: chosen ? TextStyle(color: accent) : null),
    );
  }
}

class _MenuTitle extends StatelessWidget {
  const _MenuTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}
