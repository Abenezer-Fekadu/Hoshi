import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/open_unit.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_shortcuts.dart';
import 'paged_view.dart';
import 'reader_controller.dart';
import 'strip_view.dart';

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
    final ready = switch ((open, pages)) {
      (AsyncValue(value: final open?), AsyncValue(value: final pages?)) =>
        _Reader(open: open, pages: pages),
      _ => null,
    };
    // Always dark: it keeps the attention on the page.
    return Theme(
      data: buildTheme(
        Brightness.dark,
        ref.watch(preferencesProvider.select((p) => p.accent)),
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
  const _Reader({required this.open, required this.pages});

  final OpenUnit open;
  final List<RemoteFile> pages;

  @override
  ConsumerState<_Reader> createState() => _ReaderState();
}

class _ReaderState extends ConsumerState<_Reader> {
  late final ReaderController _controller;
  var _showBars = true;

  int get _count => widget.pages.length;

  @override
  void initState() {
    super.initState();
    final resumeAt = widget.open.resumeAt;
    _controller = ReaderController(
      count: _count,
      page: resumeAt == 0 ? 0 : (resumeAt - 1).clamp(0, _count - 1),
    )..addListener(_save);
    _save();
  }

  @override
  void dispose() {
    _controller.dispose();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  void _save() {
    unawaited(
      ref
          .read(libraryRepositoryProvider)
          .saveProgress(
            key: widget.open.key,
            entry: widget.open.details.entry,
            unit: widget.open.unit,
            position: _controller.page + 1,
            total: _count,
            completed: _controller.page == _count - 1,
          ),
    );
  }

  void _toggleBars() {
    setState(() => _showBars = !_showBars);
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        _showBars ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
      ),
    );
  }

  void _step(int by) => _controller.step(by);

  void _openUnit(MediaUnit unit) =>
      context.pushReplacement(Routes.unit(widget.open.key, unit.id));

  /// Tapping the sides turns the page; the middle shows or hides the bars.
  void _onTap(TapUpDetails tap, ReadingMode mode) {
    final x = tap.localPosition.dx / MediaQuery.sizeOf(context).width;
    if (mode == ReadingMode.vertical || (x > .3 && x < .7)) {
      _toggleBars();
    } else {
      final right = x >= .7;
      _step(right == (mode == ReadingMode.leftToRight) ? 1 : -1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(preferencesProvider.select((p) => p.readingMode));
    final forward = mode == ReadingMode.rightToLeft ? -1 : 1;
    final end = _ChapterEnd(open: widget.open, onOpen: _openUnit);

    return PageShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _step(forward),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _step(-forward),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _step(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _step(-1),
        const SingleActivator(LogicalKeyboardKey.space): () => _step(1),
        const SingleActivator(LogicalKeyboardKey.escape): () => context.pop(),
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTapUp: (tap) => _onTap(tap, mode),
              child: mode == ReadingMode.vertical
                  ? StripView(
                      controller: _controller,
                      pages: widget.pages,
                      end: end,
                    )
                  : PagedView(
                      // A new direction needs a new page controller.
                      key: ValueKey(mode),
                      controller: _controller,
                      pages: widget.pages,
                      rightToLeft: mode == ReadingMode.rightToLeft,
                      end: end,
                    ),
            ),
            _Bars(
              visible: _showBars,
              open: widget.open,
              controller: _controller,
              mode: mode,
              onOpen: _openUnit,
            ),
          ],
        ),
      ),
    );
  }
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
    required this.mode,
    required this.onOpen,
  });

  final bool visible;
  final OpenUnit open;
  final ReaderController controller;
  final ReadingMode mode;
  final ValueChanged<MediaUnit> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final rightToLeft = mode == ReadingMode.rightToLeft;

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
                      open.unit.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<ReadingMode>(
                tooltip: 'Reading direction',
                icon: const Icon(Icons.auto_stories_outlined),
                initialValue: mode,
                onSelected: (mode) => ref
                    .read(preferencesProvider.notifier)
                    .update((p) => p.copyWith(readingMode: mode)),
                itemBuilder: (_) => [
                  for (final mode in ReadingMode.values)
                    PopupMenuItem(value: mode, child: Text(mode.label)),
                ],
              ),
            ],
          ),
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
                  Expanded(
                    child: Slider(
                      value: controller.page.toDouble(),
                      max: (controller.count - 1).toDouble().clamp(
                        1,
                        double.infinity,
                      ),
                      divisions: controller.count > 1
                          ? controller.count - 1
                          : null,
                      label: '${controller.page + 1}',
                      onChanged: controller.count > 1
                          ? (value) => controller.jumpTo(value.round())
                          : null,
                    ),
                  ),
                  Text(
                    '${controller.page + 1} / ${controller.count}',
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.labelLarge,
                  ),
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
