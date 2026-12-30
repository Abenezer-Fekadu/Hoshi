import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/haptics.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/share.dart';
import '../../core/sources/open_unit.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../settings/pages/reader_settings.dart';
import '../web/web_page.dart';
import 'auto_reading.dart';
import 'chapter_list.dart';
import 'reader_controller.dart';
import 'reader_look.dart';
import 'side_slider.dart';

/// The controls over the pages: what is being read and what to do with it
/// above, and how to read it below.
class ReaderBars extends ConsumerWidget {
  const ReaderBars({
    super.key,
    required this.visible,
    required this.open,
    required this.controller,
    required this.look,
    required this.webtoon,
    required this.withSlider,
    required this.onOpen,
    required this.onAuto,
    required this.onSavePage,
    required this.onSharePage,
  });

  /// How high they are.
  static const upper = 62.0;
  static const lower = 118.0;

  final bool visible;
  final OpenUnit open;
  final ReaderController controller;
  final ReaderLook look;
  final bool webtoon;
  final bool withSlider;
  final ValueChanged<MediaUnit> onOpen;
  final VoidCallback onAuto;
  final VoidCallback onSavePage;
  final VoidCallback onSharePage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auto = ref.watch(autoReadingProvider);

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
                  height: top ? upper : lower,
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

    return Stack(
      children: [
        bar(
          top: true,
          child: Row(
            children: [
              const BackButton(),
              const SizedBox(width: 8),
              Expanded(child: _Name(open)),
              _Bookmark(open),
              if (open.webUrl case final url?)
                IconButton(
                  tooltip: showsInside(url)
                      ? 'Open the web page'
                      : 'Open in the browser',
                  icon: const Icon(Icons.language_rounded),
                  onPressed: () => openWebPage(
                    context,
                    url,
                    title: open.details.entry.title,
                  ).ignore(),
                ),
              _More(
                open.webUrl,
                onSavePage: onSavePage,
                onSharePage: onSharePage,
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
          child: Column(
            children: [
              SizedBox(
                height: 56,
                child: _Pages(
                  open,
                  controller,
                  withSlider: withSlider,
                  rightToLeft: look.direction == ReaderDirection.rightToLeft,
                  onOpen: onOpen,
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    _Action(
                      Icons.format_list_bulleted_rounded,
                      'Chapters',
                      onTap: () => showChapterList(
                        context,
                        open,
                        onOpen: onOpen,
                      ).ignore(),
                    ),
                    _Action(
                      switch (look.layout) {
                        ReaderLayout.paged => Icons.crop_portrait_rounded,
                        ReaderLayout.flowing => Icons.view_day_outlined,
                        ReaderLayout.strip => Icons.view_stream_rounded,
                      },
                      look.layout.label,
                      hint: 'Change the layout',
                      onTap: () => _sheet(
                        context,
                        'Layout',
                        look.layout == ReaderLayout.strip
                            ? Icons.view_stream_rounded
                            : Icons.auto_stories_rounded,
                        SingleChildScrollView(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: LookSettings(
                            title: open.key,
                            webtoon: webtoon,
                          ),
                        ),
                      ),
                    ),
                    if (Platform.isAndroid || Platform.isIOS) const _Rotation(),
                    _Action(
                      auto
                          ? Icons.stop_circle_rounded
                          : Icons.play_circle_outline_rounded,
                      auto ? 'Stop' : 'Auto scroll',
                      selected: auto,
                      onTap: onAuto,
                    ),
                    _Action(
                      Icons.tune_rounded,
                      'Settings',
                      onTap: () => _sheet(
                        context,
                        'Reader',
                        Icons.auto_stories_rounded,
                        ReaderSheet(title: open.key, webtoon: webtoon),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ],
    );
  }

  /// Low, and without a shade, so that what is changed can be seen at once.
  static void _sheet(
    BuildContext context,
    String title,
    IconData icon,
    Widget child,
  ) => showFloatingSheet<void>(
    context,
    title: title,
    icon: icon,
    barrierColor: Colors.transparent,
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .56,
      ),
      child: child,
    ),
  ).ignore();
}

/// The title and the chapter.
class _Name extends ConsumerWidget {
  const _Name(this.open);

  final OpenUnit open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final source = ref.setting(Settings.sourceName)
        ? ref
              .watch(installedExtensionProvider(open.key.sourceId))
              .value
              ?.manifest
              .name
        : null;
    return Column(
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
            color: theme.colorScheme.onSurface.withValues(alpha: .8),
          ),
        ),
      ],
    );
  }
}

class _Bookmark extends ConsumerWidget {
  const _Bookmark(this.open);

  final OpenUnit open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on =
        ref.watch(bookmarksProvider(open.key)).value?.contains(open.unit.id) ??
        false;
    return IconButton(
      tooltip: on ? 'Remove bookmark' : 'Bookmark chapter',
      isSelected: on,
      icon: const Icon(Icons.bookmark_add_outlined),
      selectedIcon: const Icon(Icons.bookmark_rounded),
      onPressed: () => ref
          .read(libraryRepositoryProvider)
          .setBookmark(open.key, open.details.entry, open.unit.id, !on)
          .ignore(),
    );
  }
}

/// What else can be done with the chapter and the page.
class _More extends StatelessWidget {
  const _More(this.url, {required this.onSavePage, required this.onSharePage});

  final Uri? url;
  final VoidCallback onSavePage;
  final VoidCallback onSharePage;

  @override
  Widget build(BuildContext context) {
    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      VoidCallback action,
    ) => PopupMenuItem(
      value: action,
      child: Row(
        spacing: 14,
        children: [
          Icon(icon, size: 22),
          Flexible(child: Text(label)),
        ],
      ),
    );
    return PopupMenuButton<VoidCallback>(
      tooltip: 'More',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (url case final url?) ...[
          item(Icons.open_in_browser_rounded, 'Open in the browser', () async {
            final opened = await launchUrl(
              url,
              mode: LaunchMode.externalApplication,
            );
            if (!opened && context.mounted) {
              showMessage(context, 'No app here can open this page');
            }
          }),
          item(Icons.share_rounded, 'Share the link', () async {
            if (!await shareText('$url') && context.mounted) {
              showMessage(context, 'Link copied');
            }
          }),
          const PopupMenuDivider(),
        ],
        if (canSharePictures)
          item(Icons.ios_share_rounded, 'Share this page', onSharePage),
        item(Icons.save_alt_rounded, 'Save this page', onSavePage),
      ],
    );
  }
}

/// Where one is in the chapter, and the way to the ones around it.
class _Pages extends StatelessWidget {
  const _Pages(
    this.open,
    this.controller, {
    required this.withSlider,
    required this.rightToLeft,
    required this.onOpen,
  });

  final OpenUnit open;
  final ReaderController controller;
  final bool withSlider;
  final bool rightToLeft;
  final ValueChanged<MediaUnit> onOpen;

  @override
  Widget build(BuildContext context) {
    Widget button(MediaUnit? unit, IconData icon, String tooltip) => IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      onPressed: unit == null ? null : () => onOpen(unit),
    );
    // Right to left turns it around, so that every control points the way the
    // pages move.
    return Directionality(
      textDirection: rightToLeft ? TextDirection.rtl : TextDirection.ltr,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Row(
          children: [
            button(
              open.previous,
              rightToLeft ? Icons.skip_next : Icons.skip_previous,
              'Previous chapter',
            ),
            if (!withSlider)
              const Spacer()
            else
              Expanded(
                child: PagesSlider(controller, label: '${controller.page + 1}'),
              ),
            Text(
              '${controller.page + 1} / ${controller.count}',
              textDirection: TextDirection.ltr,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            if (!withSlider) const Spacer(),
            button(
              open.next,
              rightToLeft ? Icons.skip_previous : Icons.skip_next,
              'Next chapter',
            ),
          ],
        ),
      ),
    );
  }
}

/// A button of the lower bar, with its name.
class _Action extends StatelessWidget {
  const _Action(
    this.icon,
    this.label, {
    required this.onTap,
    this.hint,
    this.selected = false,
  });

  final IconData icon;
  final String label;

  /// What it does, where [label] says what is chosen.
  final String? hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurface;
    return Expanded(
      child: Pressable(
        radius: 18,
        label: hint == null ? label : '$hint, now $label',
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 3,
          children: [
            AnimatedSwitcher(
              duration: Motion.of(context, Motion.quick),
              child: Icon(icon, key: ValueKey(icon), color: color, size: 23),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(color: color),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Goes through the ways the screen can turn.
class _Rotation extends ConsumerWidget {
  const _Rotation();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.setting(Settings.rotation);
    return _Action(
      switch (now) {
        ScreenRotation.free => Icons.screen_rotation_rounded,
        ScreenRotation.portrait => Icons.stay_current_portrait_rounded,
        ScreenRotation.landscape => Icons.stay_current_landscape_rounded,
      },
      now.label,
      hint: 'Turn the screen',
      selected: now != ScreenRotation.free,
      onTap: () {
        Haptics.choose();
        const all = ScreenRotation.values;
        ref.change(Settings.rotation, all[(now.index + 1) % all.length]);
      },
    );
  }
}

/// How large the pages are, while that changes and as long as it is not the
/// usual size. A tap brings that back.
class ZoomSize extends ConsumerStatefulWidget {
  const ZoomSize(this.controller, {super.key, required this.barsVisible});

  final ReaderController controller;
  final bool barsVisible;

  @override
  ConsumerState<ZoomSize> createState() => _ZoomSizeState();
}

class _ZoomSizeState extends ConsumerState<ZoomSize> {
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
          padding: EdgeInsets.only(
            top: widget.barsVisible ? ReaderBars.upper + 12 : 8,
          ),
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
              padding: const EdgeInsets.only(bottom: ReaderBars.lower + 12),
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
