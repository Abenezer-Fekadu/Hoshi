import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mime/mime.dart';
import 'package:source_api/source_api.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/downloads/download_service.dart' show DownloadService;
import '../../core/downloads/downloads.dart';
import '../../core/haptics.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/open_unit.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/image_store.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_shortcuts.dart';
import '../settings/pages/reader_settings.dart';
import 'chapter_join.dart';
import 'full_page.dart';
import 'page_colors.dart';
import 'paged_view.dart';
import 'pull_beyond.dart';
import 'reader_chapter.dart';
import 'reader_controller.dart';
import 'reader_look.dart';
import 'side_slider.dart';
import 'strip_view.dart';
import 'tap_areas.dart';

/// Whether pages go by on their own. It stays on from one chapter to the next,
/// and ends with the reader.
final autoReadingProvider = NotifierProvider.autoDispose<AutoReading, bool>(
  AutoReading.new,
);

class AutoReading extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

class ReaderPage extends ConsumerWidget {
  const ReaderPage({super.key, required this.titleKey, required this.unitId});

  final TitleKey titleKey;
  final String unitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openUnitProvider((title: titleKey, unitId: unitId)));
    final pages = ref.watch(
      pagesProvider((sourceId: titleKey.sourceId, unitId: unitId)),
    );
    final own = ref.watch(
      preferencesProvider.select((p) => ownLook(p, titleKey)),
    );
    final webtoon = own == null && ref.setting(Settings.detectWebtoons)
        ? ref.watch(webtoonProvider((title: titleKey, unitId: unitId)))
        : const AsyncData(false);
    final ReaderLook look =
        own ??
        (webtoon.value ?? false
            ? ReaderLook.webtoon
            : ref.watch(preferencesProvider.select(ReaderLook.of)));
    final ready = switch ((open, pages)) {
      (AsyncValue(value: final open?), AsyncValue(value: final pages?))
          when webtoon.hasValue || webtoon.hasError =>
        _Reader(
          open: open,
          pages: pages,
          look: look,
          webtoon: webtoon.value ?? false,
        ),
      _ => null,
    };
    final paper = ref
        .setting(Settings.paper)
        .under(Theme.of(context).brightness);
    // Dark unless the pages lie on something light: it keeps the attention on
    // them.
    return Theme(
      data: buildTheme(
        paper.isLight ? Brightness.light : Brightness.dark,
        ref.setting(Settings.accent),
        look: ref.setting(Settings.look),
      ),
      child:
          ready ??
          Scaffold(
            appBar: AppBar(),
            body: AsyncView<Object>(
              value: open.hasError ? open : pages,
              data: (_) => const Center(child: CircularProgressIndicator()),
              onRetry: () => ref
                ..invalidate(sourceProvider(titleKey.sourceId))
                ..invalidate(detailsProvider(titleKey))
                ..invalidate(pagesProvider),
            ),
          ),
    );
  }
}

class _Reader extends ConsumerStatefulWidget {
  const _Reader({
    required this.open,
    required this.pages,
    required this.look,
    required this.webtoon,
  });

  final OpenUnit open;
  final List<RemoteFile> pages;
  final ReaderLook look;

  /// Whether [look] is what it is because the title is a webtoon.
  final bool webtoon;

  @override
  ConsumerState<_Reader> createState() => _ReaderState();
}

class _ReaderState extends ConsumerState<_Reader> {
  late final ReaderController _controller;

  /// The page that could be felt last.
  late int _felt = _controller.page;
  late final DownloadService _downloads;
  late final bool _fullScreen;
  late bool _showBars;
  Stopwatch? _lastTap;
  late final _hint = ref.read(preferencesProvider).get(Settings.tapHint);

  /// Turns pages while [autoReadingProvider] is on. A long strip moves in
  /// another way, see [ReaderController.speed].
  Timer? _turning;
  var _touching = false;

  /// The chapters that are open, one after the other.
  late List<ReaderChapter> _chapters = [
    ReaderChapter(widget.open, widget.pages),
  ];

  /// More than these would only fill the memory.
  static const _most = 5;

  /// How it goes with those that are not open yet, by their id.
  final _fetching = ValueNotifier<Map<String, Fetching>>(const {});
  final _requests = <String, ProviderSubscription<Object?>>{};

  /// The chapter that was read last, and the earliest page that was seen of
  /// it if it was entered from its end. Going back to look at something is
  /// not reading, until somebody goes on from there.
  late ReaderChapter _reading = _chapters.first;
  int? _backAt;

  OpenUnit get _open => _controller.chapter.open;

  @override
  void didUpdateWidget(_Reader old) {
    super.didUpdateWidget(old);
    if (old.look != widget.look) _keepMoving();
  }

  @override
  void initState() {
    super.initState();
    final preferences = ref.read(preferencesProvider);
    _downloads = ref.read(downloadServiceProvider);
    _fullScreen = preferences.get(Settings.fullScreen);
    _turnScreen(preferences.get(Settings.rotation));
    unawaited(
      _downloads.addAhead(
        widget.open.key,
        widget.open.details,
        widget.open.unit,
      ),
    );
    _showBars =
        !preferences.get(Settings.hideBars) && !ref.read(autoReadingProvider);
    if (!_showBars) _hideSystemBars(true);
    if (preferences.get(Settings.keepAwake)) {
      WakelockPlus.enable().ignore();
    }
    final resumeAt = widget.open.resumeAt;
    final chapter = _chapters.first;
    _controller = ReaderController(
      chapter: chapter,
      page: resumeAt == 0 ? 0 : (resumeAt - 1).clamp(0, chapter.last),
    )..addListener(_note);
    _save(chapter, _controller.page);
    _controller.addListener(_onPage);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _keepMoving();
      _lookAhead();
    });
  }

  @override
  void dispose() {
    for (final request in _requests.values) {
      request.close();
    }
    _fetching.dispose();
    _turning?.cancel();
    _between?.cancel();
    _controller.dispose();
    _hideSystemBars(false);
    _turnScreen(ScreenRotation.free);
    WakelockPlus.disable().ignore();
    unawaited(_downloads.tidy());
    super.dispose();
  }

  /// Notes where the person is now.
  void _note() {
    final ReaderController(:chapter, :page) = _controller;
    if (chapter.id != _reading.id) {
      final last = _reading;
      final forward = chapter.open.index > last.open.index;
      // Whoever goes on is through, however fast the last pages went by.
      if (forward && _backAt == null) _save(last, last.last);
      _reading = chapter;
      _backAt = forward ? null : page;
      if (forward) {
        unawaited(
          _downloads.addAhead(
            chapter.open.key,
            chapter.open.details,
            chapter.open.unit,
          ),
        );
      }
    }
    if (_backAt case final earliest?) {
      if (page > earliest) {
        _backAt = null;
      } else {
        _backAt = page;
      }
    }
    if (_backAt == null) _save(chapter, page);
    _lookAhead();
  }

  void _save(ReaderChapter chapter, int page) {
    // The last page that has to be seen for a chapter to count as read.
    final enough =
        (chapter.pages.length *
                ref.read(preferencesProvider).get(Settings.readAt))
            .ceil();
    unawaited(
      ref
          .read(libraryRepositoryProvider)
          .saveProgress(
            key: chapter.open.key,
            entry: chapter.open.details.entry,
            unit: chapter.open.unit,
            position: page + 1,
            total: chapter.pages.length,
            completed: page + 1 >= enough,
          ),
    );
  }

  bool get _continuous =>
      ref.read(preferencesProvider).get(Settings.continuous);

  /// Gets the next chapter shortly before it is needed.
  void _lookAhead() {
    final next = _chapters.last.open.next;
    if (next == null ||
        !_continuous ||
        _controller.chapter.id != _chapters.last.id ||
        _controller.page < _controller.count - 4 ||
        _fetching.value[next.id] is Failed) {
      return;
    }
    _fetch(next);
  }

  void _lookBack() {
    final previous = _chapters.first.open.previous;
    if (previous != null && _fetching.value[previous.id] is! Failed) {
      _fetch(previous);
    }
  }

  void _fetch(MediaUnit unit) {
    final state = _fetching.value[unit.id];
    if (state is Underway) return;
    final pages = pagesProvider((
      sourceId: widget.open.key.sourceId,
      unitId: unit.id,
    ));
    if (state is Failed) {
      _requests.remove(unit.id)?.close();
      ref.invalidate(pages);
    }
    // Not in the middle of drawing.
    scheduleMicrotask(() {
      if (!mounted || _fetching.value[unit.id] is Underway) return;
      _fetching.value = {..._fetching.value, unit.id: const Underway()};
      final request = ref.listenManual(pages, (_, answer) {
        if (answer.isLoading) return;
        if (answer.value case final files?) {
          _fetching.value = {..._fetching.value}..remove(unit.id);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _add(ReaderChapter(widget.open.at(unit), files));
          });
          WidgetsBinding.instance.scheduleFrame();
        } else if (answer.error case final error?) {
          _fetching.value = {
            ..._fetching.value,
            unit.id: Failed(errorMessage(error)),
          };
        }
      }, fireImmediately: true);
      _requests[unit.id] = request;
    });
  }

  void _add(ReaderChapter chapter) {
    if (_chapters.any((other) => other.id == chapter.id)) return;
    final now = _controller.chapter.id;
    final List<ReaderChapter> all;
    if (_chapters.first.open.previous?.id == chapter.id) {
      all = [chapter, ..._chapters];
      if (all.length > _most && all.last.id != now) _close(all.removeLast());
    } else if (_chapters.last.open.next?.id == chapter.id) {
      all = [..._chapters, chapter];
      if (all.length > _most && all.first.id != now) _close(all.removeAt(0));
    } else {
      return;
    }
    setState(() => _chapters = all);
  }

  void _close(ReaderChapter chapter) => _requests.remove(chapter.id)?.close();

  void _toggleBars() {
    setState(() => _showBars = !_showBars);
    _hideSystemBars(!_showBars);
    _keepMoving();
  }

  /// Starts or stops moving by itself. The controls and a finger hold it.
  void _keepMoving() {
    if (!mounted) return;
    final preferences = ref.read(preferencesProvider);
    final moves =
        ref.read(autoReadingProvider) &&
        !_showBars &&
        !_touching &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    final strip = !widget.look.isPaged;
    _controller.speed.value = moves && strip
        ? preferences.get(Settings.scrollSpeed)
        : 0;
    _turning?.cancel();
    if (!moves || strip) return;
    _turning = Timer.periodic(
      Duration(seconds: preferences.get(Settings.turnEvery).round()),
      (_) {
        // Nobody reads while the screen is off.
        final state = WidgetsBinding.instance.lifecycleState;
        if (state != null && state != AppLifecycleState.resumed) return;
        _step(1);
        // Nothing to read between two chapters.
        if (_controller.page == _controller.count - 1 &&
            _controller.chapter.id != _chapters.last.id) {
          _between?.cancel();
          _between = Timer(const Duration(seconds: 2), () {
            if (_controller.atEnd.value && (_turning?.isActive ?? false)) {
              _step(1);
            }
          });
        }
      },
    );
  }

  Timer? _between;

  /// Every page gets its full time, also after one was turned by hand.
  void _onPage() {
    if (_controller.page != _felt) {
      _felt = _controller.page;
      Haptics.turn();
    }
    if (_turning?.isActive ?? false) _keepMoving();
  }

  void _touch(bool touching) {
    _touching = touching;
    if (ref.read(autoReadingProvider)) _keepMoving();
  }

  void _toggleAuto() {
    ref.read(autoReadingProvider.notifier).toggle();
    final on = ref.read(autoReadingProvider);
    if (on && _showBars) {
      _toggleBars();
      showMessage(context, 'Tap the middle to pause or change the speed');
    }
    WakelockPlus.toggle(
      enable: on || ref.read(preferencesProvider).get(Settings.keepAwake),
    ).ignore();
    _keepMoving();
  }

  /// Unless the person wants to see the clock.
  void _hideSystemBars(bool hide) => unawaited(
    SystemChrome.setEnabledSystemUIMode(
      hide && _fullScreen
          ? SystemUiMode.immersiveSticky
          : SystemUiMode.edgeToEdge,
    ),
  );

  void _step(int by) => _controller.step(by);

  void _zoomBy(double factor) =>
      _controller.onZoomTo?.call(_controller.zoom.value * factor);

  void _openUnit(MediaUnit unit) =>
      context.pushReplacement(Routes.unit(_open.key, unit.id));

  void _onTap(TapUpDetails tap) {
    if (_controller.pinched) return;
    final preferences = ref.read(preferencesProvider);
    final Offset(:dx, :dy) = tap.localPosition;
    final Size(:width, :height) = MediaQuery.sizeOf(context);
    final at = Offset(dx / width, dy / height);
    switch (tapAreaAt(at, widget.look, preferences)) {
      case TapArea.back:
        _step(-1);
      case TapArea.forward:
        _step(1);
      case TapArea.menu:
        _toggleBars();
        // The first tap acts at once instead of waiting for a second one,
        // which takes it back.
        final again = _lastTap?.elapsedMilliseconds;
        if (again != null &&
            again < 300 &&
            _controller.onZoom != null &&
            preferences.get(Settings.doubleTapZoom)) {
          _lastTap = null;
          _controller.onZoom!(tap.localPosition);
        } else {
          _lastTap = Stopwatch()..start();
        }
    }
  }

  void _turnScreen(ScreenRotation rotation) => unawaited(
    SystemChrome.setPreferredOrientations(switch (rotation) {
      ScreenRotation.free => const [],
      ScreenRotation.portrait => const [DeviceOrientation.portraitUp],
      ScreenRotation.landscape => const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ],
    }),
  );

  void _holdPage(ReaderChapter chapter, int index) {
    if (_controller.pinched) return;
    Haptics.hold();
    switch (ref.read(preferencesProvider).get(Settings.holdPage)) {
      case HoldPage.open:
        showFullPage(
          context,
          chapter.pages[index],
          title: '${chapter.open.unit.title}, page ${index + 1}',
          onSave: () => _savePage(chapter, index),
        ).ignore();
      case HoldPage.save:
        _savePage(chapter, index).ignore();
      case HoldPage.nothing:
        break;
    }
  }

  Future<void> _savePage(ReaderChapter chapter, int index) async {
    final page = chapter.pages[index];
    try {
      final file = page.url.isScheme('file')
          ? File.fromUri(page.url)
          : await pageStore.getSingleFile('${page.url}', headers: page.headers);
      final bytes = await file.readAsBytes();
      final type = lookupMimeType('', headerBytes: bytes) ?? 'image/jpeg';
      final name =
          '${chapter.open.details.entry.title} ${chapter.open.unit.title} '
                  '${index + 1}'
              .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '');
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Save this page',
        fileName: '$name.${extensionFromMime(type)}',
        bytes: bytes,
        mimeType: type,
      );
      if (saved != null && mounted) showMessage(context, 'Page saved');
    } on Exception {
      if (mounted) showMessage(context, 'This page could not be saved.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ReaderLook(:layout, :direction) = widget.look;
    ref.listen(
      preferencesProvider.select((p) => p.get(Settings.keepAwake)),
      (_, on) => WakelockPlus.toggle(enable: on).ignore(),
    );
    ref.listen(
      preferencesProvider.select((p) => p.get(Settings.rotation)),
      (_, rotation) => _turnScreen(rotation),
    );
    for (final setting in [Settings.scrollSpeed, Settings.turnEvery]) {
      ref.listen(
        preferencesProvider.select((p) => p.get(setting)),
        (_, _) => _keepMoving(),
      );
    }
    ref.watch(autoReadingProvider);
    final crop = ref.setting(Settings.cropBorders);
    final loadAhead = ref.setting(Settings.loadAhead).round();
    final fitWidth = ref.setting(Settings.pageFit) == PageFit.width;
    final volumeForward = ref.setting(Settings.swapVolumeKeys) ? -1 : 1;
    final forward = direction == ReaderDirection.rightToLeft ? -1 : 1;
    final down = direction == ReaderDirection.up ? -1 : 1;
    final width = ref.setting(Settings.stripWidth);
    final gap = ref.setting(
      layout == ReaderLayout.flowing ? Settings.flowingGap : Settings.stripGap,
    );
    final closeUp = ref.setting(Settings.closeUp);
    final split = layout == ReaderLayout.strip
        ? ref.setting(Settings.splitWide)
        : SplitWide.never;
    final inverted = ref.setting(Settings.inverted);
    final colors = ref.watch(preferencesProvider.select(PageColors.of));
    final paper = colors.of(
      ref.setting(Settings.paper).under(Theme.of(context).brightness).color,
    );
    final margins = ref.setting(Settings.stripMargins);
    final coverAlone = ref.setting(Settings.coverAlone);
    final turnWide = ref.setting(Settings.turnWide);
    final screen = MediaQuery.sizeOf(context);
    final two = switch (ref.setting(Settings.twoPages)) {
      TwoPages.never => false,
      TwoPages.automatic => screen.width > screen.height,
      TwoPages.always => true,
    };
    final slider = ref.setting(Settings.pageSlider);
    final hold = ref.setting(Settings.holdPage) == HoldPage.nothing
        ? null
        : _holdPage;
    final continuous = ref.setting(Settings.continuous);
    ref.listen(
      preferencesProvider.select((p) => p.get(Settings.continuous)),
      (_, _) => _lookAhead(),
    );
    final chapters = continuous ? _chapters : [_controller.chapter];
    final leading = continuous && chapters.first.open.previous != null;
    Widget join(JoinItem join) => continuous
        ? ChapterJoin(
            join,
            controller: _controller,
            fetching: _fetching,
            onFetch: _fetch,
            reversed: direction == ReaderDirection.up,
            sideways: direction.axis == Axis.horizontal,
          )
        : _ChapterEnd(open: join.before!.open, onOpen: _openUnit);
    final next = chapters.last.open.next;
    final previous = chapters.first.open.previous;
    Widget view = layout != ReaderLayout.paged
        ? StripView(
            // Another size needs other positions.
            key: ValueKey((
              layout,
              direction,
              width,
              gap,
              crop,
              closeUp,
              split,
            )),
            direction: direction,
            whole: layout == ReaderLayout.flowing,
            closeUp: closeUp,
            maxWidth: width,
            margins: margins,
            zoomOut: ref.setting(Settings.zoomOut),
            split: split,
            inverted: inverted,
            gap: gap,
            crop: crop,
            loadAhead: loadAhead,
            onHold: hold,
            controller: _controller,
            chapters: chapters,
            leading: leading,
            onBeginning: _lookBack,
            join: join,
          )
        : PagedView(
            // A new direction needs a new page controller.
            key: ValueKey((
              direction,
              crop,
              fitWidth,
              two,
              coverAlone,
              turnWide,
            )),
            controller: _controller,
            chapters: chapters,
            leading: leading,
            onBeginning: _lookBack,
            join: join,
            paper: paper,
            inverted: inverted,
            book:
                direction.axis == Axis.horizontal &&
                ref.setting(Settings.pageTurn) == PageTurn.book,
            direction: direction,
            two: two,
            coverAlone: coverAlone,
            turnWide: turnWide,
            crop: crop,
            fitWidth: fitWidth,
            loadAhead: loadAhead,
            onHold: hold,
            animate: ref.setting(Settings.animateTurns),
          );
    if (!continuous && ref.setting(Settings.pullForNext)) {
      view = PullBeyond(
        axis: direction.axis,
        reversed: direction.reversed,
        next: next?.title,
        previous: previous?.title,
        onNext: next == null ? null : () => _openUnit(next),
        onPrevious: previous == null ? null : () => _openUnit(previous),
        child: view,
      );
    }

    return PageShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _step(forward),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _step(-forward),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _step(down),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _step(-down),
        const SingleActivator(LogicalKeyboardKey.space): () => _step(1),
        if (Platform.isAndroid && ref.setting(Settings.volumeKeys)) ...{
          const SingleActivator(LogicalKeyboardKey.audioVolumeDown): () =>
              _step(volumeForward),
          const SingleActivator(LogicalKeyboardKey.audioVolumeUp): () =>
              _step(-volumeForward),
        },
        for (final key in const [
          LogicalKeyboardKey.equal,
          LogicalKeyboardKey.add,
          LogicalKeyboardKey.numpadAdd,
        ])
          SingleActivator(key): () => _zoomBy(1.25),
        for (final key in const [
          LogicalKeyboardKey.minus,
          LogicalKeyboardKey.numpadSubtract,
        ])
          SingleActivator(key): () => _zoomBy(.8),
        const SingleActivator(LogicalKeyboardKey.digit0): () =>
            _controller.onZoomTo?.call(1),
        const SingleActivator(LogicalKeyboardKey.keyA): _toggleAuto,
        const SingleActivator(LogicalKeyboardKey.escape): () => context.pop(),
      },
      child: Scaffold(
        backgroundColor: paper,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Listener(
              onPointerDown: (_) => _touch(true),
              onPointerUp: (_) => _touch(false),
              onPointerCancel: (_) => _touch(false),
              child: GestureDetector(
                onTapUp: _onTap,
                child: ImageFiltered(
                  enabled: !colors.isPlain,
                  imageFilter: colors.filter,
                  child: view,
                ),
              ),
            ),
            if (ref.setting(Settings.pageNumber))
              _PageNumber(_controller, visible: !_showBars),
            if (_hint) TapAreasHint(widget.look, ref.read(preferencesProvider)),
            if (slider == PageSlider.side || slider == PageSlider.left)
              SideSlider(
                _controller,
                visible: _showBars,
                left: slider == PageSlider.left,
                upwards: direction == ReaderDirection.up,
              ),
            _ZoomSize(_controller, barsVisible: _showBars),
            ListenableBuilder(
              listenable: _controller,
              builder: (_, _) => _Bars(
                visible: _showBars,
                open: _open,
                controller: _controller,
                look: widget.look,
                webtoon: widget.webtoon,
                withSlider: slider == PageSlider.below,
                onOpen: _openUnit,
                onAuto: _toggleAuto,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Where one is, while the bars are away.
class _PageNumber extends StatelessWidget {
  const _PageNumber(this.controller, {required this.visible});

  final ReaderController controller;
  final bool visible;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SafeArea(
      minimum: const EdgeInsets.all(10),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: Motion.of(context, Motion.standard),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x990B0D12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              child: ListenableBuilder(
                listenable: controller,
                builder: (_, _) => Text(
                  '${controller.page + 1} / ${controller.count}',
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ChapterEnd extends StatelessWidget {
  const _ChapterEnd({required this.open, required this.onOpen});

  final OpenUnit open;
  final ValueChanged<MediaUnit> onOpen;

  @override
  Widget build(BuildContext context) {
    final next = open.next;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'End of ${open.unit.title}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 20),
        if (next != null)
          FilledButton(
            onPressed: () => onOpen(next),
            child: Text('Read ${next.title}'),
          )
        else ...[
          const Text('You are up to date.'),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => context.pop(),
            child: const Text('Close'),
          ),
        ],
      ],
    );
  }
}

class _Bars extends ConsumerWidget {
  const _Bars({
    required this.visible,
    required this.open,
    required this.controller,
    required this.look,
    required this.webtoon,
    required this.withSlider,
    required this.onOpen,
    required this.onAuto,
  });

  final VoidCallback onAuto;
  final bool visible;
  final OpenUnit open;
  final ReaderController controller;
  final ReaderLook look;
  final bool webtoon;
  final bool withSlider;
  final ValueChanged<MediaUnit> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final rightToLeft = look.direction == ReaderDirection.rightToLeft;
    final source = ref.setting(Settings.sourceName)
        ? ref
              .watch(installedExtensionProvider(open.key.sourceId))
              .value
              ?.manifest
              .name
        : null;
    final auto = ref.watch(autoReadingProvider);
    final bookmarked =
        ref.watch(bookmarksProvider(open.key)).value?.contains(open.unit.id) ??
        false;

    Widget bar({required bool top, required Widget child}) => Align(
      alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : Offset(0, top ? -1.2 : 1.2),
        duration: Motion.of(context, Motion.standard),
        curve: Motion.settle,
        child: ExcludeFocus(
          child: SafeArea(
            minimum: const EdgeInsets.all(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: FloatingPanel(
                opacity: ref.setting(Settings.barOpacity),
                child: SizedBox(
                  height: 62,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Widget chapterButton(MediaUnit? unit, IconData icon, String tooltip) =>
        IconButton(
          tooltip: tooltip,
          icon: Icon(icon),
          onPressed: unit == null ? null : () => onOpen(unit),
        );

    return Stack(
      children: [
        bar(
          top: true,
          child: Row(
            children: [
              const BackButton(),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      open.details.entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      [open.unit.title, ?source].join(', '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: .8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: bookmarked ? 'Remove bookmark' : 'Bookmark chapter',
                isSelected: bookmarked,
                icon: const Icon(Icons.bookmark_add_outlined),
                selectedIcon: const Icon(Icons.bookmark_rounded),
                onPressed: () => ref
                    .read(libraryRepositoryProvider)
                    .setBookmark(
                      open.key,
                      open.details.entry,
                      open.unit.id,
                      !bookmarked,
                    )
                    .ignore(),
              ),
              IconButton(
                tooltip: auto ? 'Stop auto scroll' : 'Auto scroll',
                isSelected: auto,
                icon: Icon(
                  auto
                      ? Icons.stop_circle_rounded
                      : Icons.play_circle_outline_rounded,
                ),
                onPressed: onAuto,
              ),
              IconButton(
                tooltip: 'Reader settings',
                icon: const Icon(Icons.tune_rounded),
                onPressed: () => showFloatingSheet<void>(
                  context,
                  title: 'Reader',
                  icon: Icons.auto_stories_rounded,
                  // What is changed can be seen at once.
                  barrierColor: Colors.transparent,
                  builder: (_) =>
                      ReaderSheet(title: open.key, webtoon: webtoon),
                ),
              ),
            ],
          ),
        ),
        if (auto)
          // It would cover the way to the next chapter.
          ValueListenableBuilder(
            valueListenable: controller.atEnd,
            builder: (_, atEnd, _) =>
                _AutoSpeed(visible: visible && !atEnd, strip: !look.isPaged),
          ),
        bar(
          top: false,
          // Right to left turns the whole bar around, so that every control
          // points the way the pages move.
          child: Directionality(
            textDirection: rightToLeft ? TextDirection.rtl : TextDirection.ltr,
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => Row(
                children: [
                  chapterButton(
                    open.previous,
                    rightToLeft ? Icons.skip_next : Icons.skip_previous,
                    'Previous chapter',
                  ),
                  if (!withSlider)
                    const Spacer()
                  else
                    Expanded(
                      child: PagesSlider(
                        controller,
                        label: '${controller.page + 1}',
                      ),
                    ),
                  Text(
                    '${controller.page + 1} / ${controller.count}',
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.labelLarge,
                  ),
                  if (!withSlider) const Spacer(),
                  chapterButton(
                    open.next,
                    rightToLeft ? Icons.skip_previous : Icons.skip_next,
                    'Next chapter',
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// How large the pages are, while that changes and as long as it is not the
/// usual size. A tap brings that back.
class _ZoomSize extends ConsumerStatefulWidget {
  const _ZoomSize(this.controller, {required this.barsVisible});

  final ReaderController controller;
  final bool barsVisible;

  @override
  ConsumerState<_ZoomSize> createState() => _ZoomSizeState();
}

class _ZoomSizeState extends ConsumerState<_ZoomSize> {
  Timer? _away;
  late var _percent = _now;

  int get _now => (widget.controller.zoom.value * 100).round();

  @override
  void initState() {
    super.initState();
    widget.controller.zoom.addListener(_onZoom);
  }

  @override
  void dispose() {
    widget.controller.zoom.removeListener(_onZoom);
    _away?.cancel();
    super.dispose();
  }

  void _onZoom() {
    if (_now == _percent) return;
    _away?.cancel();
    _away = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _away = null);
    });
    setState(() => _percent = _now);
  }

  @override
  Widget build(BuildContext context) {
    final changed = _percent != 100;
    final visible = _away != null || widget.barsVisible && changed;
    return SafeArea(
      minimum: const EdgeInsets.all(12),
      child: Align(
        alignment: Alignment.topCenter,
        child: AnimatedPadding(
          duration: Motion.of(context, Motion.standard),
          curve: Motion.settle,
          padding: EdgeInsets.only(top: widget.barsVisible ? 74 : 8),
          child: IgnorePointer(
            ignoring: !visible,
            child: AnimatedOpacity(
              opacity: visible ? 1 : 0,
              duration: Motion.of(context, Motion.standard),
              child: Pressable(
                radius: 20,
                label: 'Back to the usual size',
                onTap: () => widget.controller.onZoomTo?.call(1),
                child: FloatingPanel(
                  radius: 20,
                  opacity: ref.setting(Settings.barOpacity),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        Text(
                          '$_percent%',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        if (changed)
                          const Icon(Icons.zoom_in_map_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How fast it goes, above the lower bar.
class _AutoSpeed extends ConsumerWidget {
  const _AutoSpeed({required this.visible, required this.strip});

  final bool visible;
  final bool strip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setting = strip ? Settings.scrollSpeed : Settings.turnEvery;
    final value = ref.setting(setting);
    final options = setting.options;
    final at = options.indexOf(value);
    // More seconds for each page is slower.
    void change(int by) => ref.change(
      setting,
      options[(at + (strip ? by : -by)).clamp(0, options.length - 1)],
    );
    final slowest = strip ? at <= 0 : at >= options.length - 1;
    final fastest = strip ? at >= options.length - 1 : at <= 0;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: Motion.of(context, Motion.standard),
        child: SafeArea(
          minimum: const EdgeInsets.all(12),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 74),
              child: ExcludeFocus(
                child: FloatingPanel(
                  opacity: ref.setting(Settings.barOpacity),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Slower',
                          icon: const Icon(Icons.remove_rounded),
                          onPressed: slowest ? null : () => change(-1),
                        ),
                        SizedBox(
                          width: 130,
                          child: Text(
                            strip
                                ? 'Speed ${at + 1} of ${options.length}'
                                : 'Every ${value.round()} seconds',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Faster',
                          icon: const Icon(Icons.add_rounded),
                          onPressed: fastest ? null : () => change(1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
