import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/downloads/downloads.dart';
import '../../core/format.dart';
import '../../core/library_repository.dart';
import '../../core/local/local_source.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/open_unit.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/motion.dart';
import '../downloads/start_downloads.dart';
import '../settings/settings_widgets.dart' show plainNumber;

/// All chapters of what is being read, to go to any of them.
Future<void> showChapterList(
  BuildContext context,
  OpenUnit open, {
  required ValueChanged<MediaUnit> onOpen,
}) => showFloatingSheet<void>(
  context,
  title: 'Chapters',
  subtitle: open.details.entry.title,
  icon: Icons.format_list_bulleted_rounded,
  cover: open.details.entry.cover,
  builder: (context) => ChapterList(
    open,
    onOpen: (unit) {
      Navigator.pop(context);
      if (unit.id != open.unit.id) onOpen(unit);
    },
  ),
);

class ChapterList extends ConsumerStatefulWidget {
  const ChapterList(this.open, {super.key, required this.onOpen});

  final OpenUnit open;
  final ValueChanged<MediaUnit> onOpen;

  @override
  ConsumerState<ChapterList> createState() => _ChapterListState();
}

class _ChapterListState extends ConsumerState<ChapterList> {
  final _words = TextEditingController();

  /// Chapters are offered in groups of this many.
  late final _group = switch (widget.open.details.units.length) {
    <= 300 => 25,
    <= 800 => 50,
    _ => 100,
  };

  /// Which group is shown, or null for all.
  int? _part;

  /// Whether the list begins at the chapter that is being read.
  var _toReading = true;
  var _shownTimes = 0;

  /// What the last tap on the download button did.
  String? _said;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  /// Shows another list, which needs a place of its own to begin at.
  void _show(VoidCallback change, {bool toReading = false}) => setState(() {
    change();
    _said = null;
    _shownTimes++;
    _toReading = toReading;
  });

  /// Fetches those of [units] that are not here yet.
  Future<void> _download(
    List<MediaUnit> units,
    Map<String, Download> here,
  ) async {
    final OpenUnit(:key, :details) = widget.open;
    final missing = [
      for (final unit in units)
        if (!here.containsKey(unit.id)) unit,
    ];
    // Said here, because this sheet would hide a message at the bottom.
    setState(
      () => _said = missing.isEmpty
          ? 'These are downloaded or on their way'
          : 'Downloading ${missing.length} '
                '${missing.length == 1 ? 'chapter' : 'chapters'}',
    );
    await startDownloads(context, ref, key, details.entry, missing);
  }

  @override
  Widget build(BuildContext context) {
    final OpenUnit(:key, :details, :index) = widget.open;
    final units = details.units;
    final progress = ref.watch(progressProvider(key)).value ?? const {};
    final bookmarks = ref.watch(bookmarksProvider(key)).value ?? const {};
    final here =
        ref.watch(titleDownloadsProvider(key)).value ??
        const <String, Download>{};
    final lastFirst = ref.setting(Settings.lastChapterFirst);
    final extent = MediaQuery.textScalerOf(context).scale(62);
    final found = findChapters(units, _words.text);
    final searching = _words.text.trim().isNotEmpty;
    // Words look everywhere, also outside of the group.
    final from = searching || _part == null ? 0 : _part! * _group;
    final inPart = searching || _part == null
        ? found
        : found.skip(from).take(_group).toList();
    final shown = lastFirst ? inPart.reversed.toList() : inPart;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (units.length > 8) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _words,
              onChanged: (_) => _show(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Number or name',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: searching
                    ? IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => _show(_words.clear, toReading: true),
                      )
                    : null,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            child: Row(
              children: [
                if (searching)
                  Text('${shown.length} of ${units.length}')
                else if (units.length > _group)
                  _Parts(
                    names: {
                      null: 'All',
                      for (var i = 0; i * _group < units.length; i++)
                        i: spanOfChapters(units.skip(i * _group).take(_group)),
                    },
                    current: _part,
                    onChosen: (part) => _show(
                      () => _part = part,
                      toReading: part == null || part == index ~/ _group,
                    ),
                  )
                else
                  Text('${units.length} chapters'),
                const Spacer(),
                if (_part != null &&
                    !searching &&
                    key.sourceId != localSourceId)
                  IconButton(
                    tooltip: 'Download these chapters',
                    icon: const Icon(Icons.download_rounded),
                    onPressed: () => _download([
                      for (final i in found.skip(from).take(_group)) units[i],
                    ], here),
                  ),
                IconButton(
                  tooltip: 'To the chapter you are reading',
                  icon: const Icon(Icons.my_location_rounded),
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    _show(() {
                      _words.clear();
                      if (_part != null) _part = index ~/ _group;
                    }, toReading: true);
                  },
                ),
                IconButton(
                  tooltip: lastFirst
                      ? 'Begin with the first chapter'
                      : 'Begin with the last chapter',
                  isSelected: lastFirst,
                  icon: const Icon(Icons.swap_vert_rounded),
                  onPressed: () {
                    _show(() {});
                    ref.change(Settings.lastChapterFirst, !lastFirst).ignore();
                  },
                ),
              ],
            ),
          ),
        ],
        if (_said case final said?)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                said,
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          ),
        Flexible(
          child: SizedBox(
            // As tall as all of them, so that it does not jump while typing.
            height: min(
              units.length * extent + 16,
              MediaQuery.sizeOf(context).height * .5,
            ),
            child: shown.isEmpty
                ? const Center(child: Text('No chapter like that'))
                : _Rows(
                    key: ValueKey(_shownTimes),
                    count: shown.length,
                    extent: extent,
                    middle: _toReading ? shown.indexOf(index) : -1,
                    row: (i) {
                      final unit = units[shown[i]];
                      return _Chapter(
                        unit,
                        reading: shown[i] == index,
                        progress: progress[unit.id],
                        bookmarked: bookmarks.contains(unit.id),
                        onTap: () => widget.onOpen(unit),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

/// Rows of the same height that begin with the [middle] one in sight, or at
/// the top when that is not among them.
class _Rows extends StatefulWidget {
  const _Rows({
    super.key,
    required this.count,
    required this.extent,
    required this.middle,
    required this.row,
  });

  final int count;
  final double extent;
  final int middle;
  final Widget Function(int index) row;

  @override
  State<_Rows> createState() => _RowsState();
}

class _RowsState extends State<_Rows> {
  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _Rows(:count, :extent, :middle, :row) = widget;
    return LayoutBuilder(
      builder: (context, space) {
        final scroll = _scroll ??= ScrollController(
          initialScrollOffset: middle < 0
              ? 0
              : ((middle + .5) * extent - space.maxHeight / 2).clamp(
                  0,
                  max(0, count * extent + 16 - space.maxHeight),
                ),
        );
        return Scrollbar(
          controller: scroll,
          interactive: true,
          child: ListView.builder(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            itemExtent: extent,
            itemCount: count,
            itemBuilder: (_, i) => row(i),
          ),
        );
      },
    );
  }
}

/// Which group of chapters to show, as a menu with [names].
class _Parts extends StatelessWidget {
  const _Parts({
    required this.names,
    required this.current,
    required this.onChosen,
  });

  final Map<int?, String> names;
  final int? current;
  final ValueChanged<int?> onChosen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.surfaceContainerHighest),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        maximumSize: WidgetStatePropertyAll(
          Size(280, MediaQuery.sizeOf(context).height * .45),
        ),
      ),
      menuChildren: [
        for (final MapEntry(key: part, value: name) in names.entries)
          MenuItemButton(
            onPressed: () => onChosen(part),
            trailingIcon: part == current
                ? Icon(Icons.check_rounded, color: colors.primary)
                : null,
            child: SizedBox(
              width: 130,
              child: Text(
                part == null ? 'All chapters' : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
      builder: (context, menu, _) => FilledButton.tonalIcon(
        iconAlignment: IconAlignment.end,
        icon: const Icon(Icons.expand_more_rounded),
        label: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 110),
          child: Text(
            current == null ? 'All chapters' : names[current]!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}

/// The places in [units] of those that [words] are about. A number is the
/// number of a chapter, with those that begin with it after it.
List<int> findChapters(List<MediaUnit> units, String words) {
  final wanted = words.trim().toLowerCase();
  final all = [for (var i = 0; i < units.length; i++) i];
  if (wanted.isEmpty) return all;
  if (double.tryParse(wanted) != null) {
    final byNumber = [
      for (final i in all)
        if (units[i].number case final number?
            when plainNumber(number).startsWith(wanted))
          i,
    ];
    if (byNumber.isNotEmpty) return byNumber;
  }
  final parts = wanted.split(RegExp(r'\s+'));
  return [
    for (final i in all)
      if (parts.every(units[i].title.toLowerCase().contains)) i,
  ];
}

/// "1–25", or their places when they have no numbers.
String spanOfChapters(Iterable<MediaUnit> units) {
  final (first, last) = (units.first, units.last);
  final (from, to) = (first.number, last.number);
  if (from == null || to == null) return '${first.title} – ${last.title}';
  return from == to
      ? plainNumber(from)
      : '${plainNumber(from)}–${plainNumber(to)}';
}

class _Chapter extends StatelessWidget {
  const _Chapter(
    this.unit, {
    required this.reading,
    required this.progress,
    required this.bookmarked,
    required this.onTap,
  });

  final MediaUnit unit;
  final bool reading;
  final UnitProgress? progress;
  final bool bookmarked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final finished = progress?.completed ?? false;
    final date = unit.publishedAt;
    final about = [
      if (reading)
        'You are reading this'
      else if (finished)
        'Finished'
      else if (progress case final progress?)
        'Page ${progress.position} of ${progress.total}',
      if (date != null) formatDay(context, date.toLocal()),
    ].join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Pressable(
        radius: 18,
        selected: reading,
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: reading ? colors.primaryContainer : null,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        unit.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: reading
                              ? colors.onPrimaryContainer
                              : finished
                              ? colors.onSurfaceVariant
                              : null,
                        ),
                      ),
                      if (about.isNotEmpty)
                        Text(
                          about,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: reading
                                ? colors.onPrimaryContainer
                                : colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (bookmarked)
                  Icon(
                    Icons.bookmark_rounded,
                    size: 20,
                    color: colors.primary,
                    semanticLabel: 'Bookmarked',
                  ),
                if (finished)
                  Icon(
                    Icons.check_rounded,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
