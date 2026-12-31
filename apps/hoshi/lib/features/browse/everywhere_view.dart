import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaEntry;

import '../../app/theme.dart';
import '../../core/sources/extension_service.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/title_tile.dart';
import '../extensions/extension_widgets.dart';
import 'browse_page.dart';
import 'everywhere.dart';

/// What all extensions found, one shelf for each that has something.
class EverywhereView extends ConsumerWidget {
  const EverywhereView(
    this.search, {
    super.key,
    required this.onShowAll,
    this.onlyFound = true,
    this.onlyClose = false,
  });

  final EverywhereKey search;

  /// Whether to leave out the extensions that have nothing.
  final bool onlyFound;

  /// Whether to leave out titles that do not have all of the words.
  final bool onlyClose;

  /// Gets the id of an extension.
  final ValueChanged<String> onShowAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(everywhereProvider(search));
    final Everywhere(:failed) = now;
    final found = [
      for (final (:source, :entries) in now.found)
        if (_fitting(entries) case final fitting when fitting.isNotEmpty)
          (source: source, entries: fitting),
    ];
    final without = [
      ...now.without,
      for (final one in now.found)
        if (_fitting(one.entries).isEmpty) one.source,
    ];
    final quiet = Theme.of(context).colorScheme.onSurfaceVariant;
    Widget line(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 6),
      child: Text(text, style: TextStyle(color: quiet)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line(
          now.isDone
              ? 'Found in ${found.length} of ${now.total} extensions'
              : 'Asked ${now.answered} of ${now.total} extensions, '
                    'found in ${found.length}',
        ),
        // Keeps its place when done, so that nothing moves.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: gutter),
          child: SizedBox(
            height: 3,
            child: now.isDone
                ? null
                : LinearProgressIndicator(
                    value: now.answered / now.total,
                    borderRadius: BorderRadius.circular(2),
                  ),
          ),
        ),
        Expanded(
          child: onlyFound && now.isDone && found.isEmpty && failed.isEmpty
              ? MessageView(
                  icon: Icons.search_off,
                  title: 'No results for “${search.query}”',
                  message: onlyClose && now.found.isNotEmpty
                      ? 'There is something similar. Switch off “Close matches” '
                            'to see it.'
                      : 'Check the spelling or try fewer words.',
                )
              : ListView.builder(
                  itemCount: found.length + 1,
                  itemBuilder: (context, index) {
                    if (index < found.length) {
                      final (:source, :entries) = found[index];
                      return Column(
                        key: ValueKey(source.id),
                        children: [
                          SectionTitle(
                            source.manifest.name,
                            trailing: TextButton(
                              onPressed: () => onShowAll(source.id),
                              child: const Text('Show all'),
                            ),
                          ),
                          TitleShelf(
                            count: entries.length,
                            itemBuilder: (index) =>
                                sourceTile(context, source.id, entries[index]),
                          ),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 20),
                        if (!onlyFound) ...[
                          for (final (:source, :error) in failed)
                            _Quiet(
                              source,
                              errorMessage(error),
                              isError: true,
                              onTap: () => onShowAll(source.id),
                            ),
                          for (final source in without)
                            _Quiet(
                              source,
                              'Nothing found',
                              onTap: () => onShowAll(source.id),
                            ),
                        ] else if (failed.isNotEmpty) ...[
                          for (final (source: _, :error) in failed.take(5))
                            line(errorMessage(error)),
                          if (failed.length > 5)
                            line('${failed.length - 5} more did not answer.'),
                        ],
                        if (failed.isNotEmpty)
                          Align(
                            child: TextButton(
                              onPressed: () =>
                                  ref.invalidate(everywhereProvider(search)),
                              child: const Text('Try again'),
                            ),
                          ),
                        if (onlyFound && now.isDone && without.isNotEmpty)
                          line(
                            'Nothing in ${without.take(8).map((s) => s.manifest.name).join(', ')}'
                            '${without.length > 8 ? ' and ${without.length - 8} more' : ''}.',
                          ),
                        const BottomClearance(),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  List<MediaEntry> _fitting(List<MediaEntry> entries) => !onlyClose
      ? entries
      : [
          for (final entry in entries)
            if (isClose(search.query, entry.title)) entry,
        ];
}

/// An extension that found nothing, or did not answer.
class _Quiet extends StatelessWidget {
  const _Quiet(
    this.source,
    this.note, {
    required this.onTap,
    this.isError = false,
  });

  final InstalledExtension source;
  final String note;
  final bool isError;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: gutter),
    leading: ExtensionBadge(source.manifest, size: 38, marked: false),
    title: Text(source.manifest.name),
    subtitle: Text(
      note,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: isError
          ? TextStyle(color: Theme.of(context).colorScheme.error)
          : null,
    ),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );
}
