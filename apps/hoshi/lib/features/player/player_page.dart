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
import '../../core/downloads/downloads.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/providers.dart';
import '../../core/sources/open_unit.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_shortcuts.dart';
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
          data: (open) => _Player(open: open),
          onRetry: () => ref
            ..invalidate(sourceProvider(titleKey.sourceId))
            ..invalidate(detailsProvider(titleKey)),
        ),
      ),
    );
  }
}

class _Player extends ConsumerStatefulWidget {
  const _Player({required this.open});

  final OpenUnit open;

  @override
  ConsumerState<_Player> createState() => _PlayerState();
}

class _PlayerState extends ConsumerState<_Player> {
  // Kept because `ref` cannot be used in dispose, where progress is saved last.
  late final LibraryRepository _library = ref.read(libraryRepositoryProvider);

  late final _downloads = ref.read(downloadServiceProvider);
  late final _watchedAt = ref.read(preferencesProvider).get(Settings.watchedAt);

  late final _playlist = EpisodePlaylist(
    titleKey: widget.open.key,
    details: widget.open.details,
    source: () => ref.read(sourceProvider(widget.open.key.sourceId).future),
    library: _library,
    client: ref.read(httpClientProvider),
    downloaded: (unitId) => _downloads.streams((
      sourceId: widget.open.key.sourceId,
      unitId: unitId,
    )),
    showSubtitles: ref.read(preferencesProvider).get(Settings.subtitles),
    preferSmall:
        ref.read(preferencesProvider).get(Settings.videoQuality) ==
        VideoQuality.small,
  );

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
    )..addListener(_noteSubtitles);
    final speed = ref.read(preferencesProvider).get(Settings.speed);
    if (speed != 1) unawaited(_lumen.setRate(speed));
    unawaited(_lumen.openAll(_playlist.items, index: widget.open.index));
  }

  @override
  void dispose() {
    if (_fullscreen) unawaited(defaultExitNativeFullscreen());
    _lumen
      ..removeListener(_noteSubtitles)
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
      autoSkip: preferences.get(Settings.skipIntros),
      seekStep: preferences.get(Settings.seekStep).round(),
      longPressRate: preferences.get(Settings.holdSpeed),
      doubleTapSeek: preferences.get(Settings.doubleTapSeek),
      swipeBrightness: swipe,
      swipeVolume: swipe,
      background: preferences.get(Settings.playInBackground),
      incognito: preferences.get(Settings.incognito),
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
    try {
      final prepared = await _playlist.prepare(item);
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
  }) => unawaited(
    _library.saveProgress(
      key: widget.open.key,
      entry: widget.open.details.entry,
      unit: _playlist.unitOf(item),
      position: position.inSeconds,
      total: duration.inSeconds,
      completed: finished || position >= duration * _watchedAt,
    ),
  );

  /// Remembers subtitles being changed or turned off for the next episode.
  void _noteSubtitles() {
    if (_lumen.status == LumenStatus.ready && _lumen.started) {
      _playlist.subtitles = (label: _lumen.textTrack?.label);
    }
  }

  void _setQuality(VideoStream stream) {
    _playlist.quality = stream.label;
    unawaited(
      _lumen.openAll(
        _playlist.items,
        index: _lumen.index,
        startTime: _lumen.video?.value.position,
      ),
    );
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
            _QualityButton(
              controller: _lumen,
              playlist: _playlist,
              onSelected: _setQuality,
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
/// links instead, and this switches between those.
class _QualityButton extends StatelessWidget {
  const _QualityButton({
    required this.controller,
    required this.playlist,
    required this.onSelected,
  });

  final LumenController controller;
  final EpisodePlaylist playlist;
  final ValueChanged<VideoStream> onSelected;

  @override
  Widget build(BuildContext context) {
    if (playlist.streams.length < 2) return const SizedBox.shrink();
    final current = playlist.current;
    return MenuAnchor(
      onOpen: () => controller.hold('quality', true),
      onClose: () => controller.hold('quality', false),
      menuChildren: [
        for (final stream in playlist.streams)
          MenuItemButton(
            leadingIcon: Icon(
              Icons.check_rounded,
              color: stream == current ? null : Colors.transparent,
            ),
            onPressed: stream == current ? null : () => onSelected(stream),
            child: Text(stream.label),
          ),
      ],
      builder: (context, menu, _) => LumenButton(
        controller,
        icon: Icons.high_quality_rounded,
        label: 'Version: ${current?.label}',
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}
