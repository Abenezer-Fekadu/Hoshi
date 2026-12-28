import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/title_tile.dart';
import 'browse_page.dart';
import 'everywhere.dart';

/// What all extensions found, one shelf for each that has something.
class EverywhereView extends ConsumerWidget {
  const EverywhereView(this.search, {super.key, required this.onShowAll});

  final EverywhereKey search;

  /// Gets the id of an extension.
  final ValueChanged<String> onShowAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(everywhereProvider(search));
    final Everywhere(:found, :without, :failed) = now;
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
          child: now.isDone && found.isEmpty && failed.isEmpty
              ? MessageView(
                  icon: Icons.search_off,
                  title: 'No results for “${search.query}”',
                  message: 'Check the spelling or try fewer words.',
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
                        if (failed.isNotEmpty) ...[
                          for (final (source: _, :error) in failed.take(5))
                            line(errorMessage(error)),
                          if (failed.length > 5)
                            line('${failed.length - 5} more did not answer.'),
                          Align(
                            child: TextButton(
                              onPressed: () =>
                                  ref.invalidate(everywhereProvider(search)),
                              child: const Text('Try again'),
                            ),
                          ),
                        ],
                        if (now.isDone && without.isNotEmpty)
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
}
