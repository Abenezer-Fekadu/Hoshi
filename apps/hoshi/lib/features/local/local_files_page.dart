import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/local/file_index.dart';
import '../../core/local/folders.dart';
import '../../core/local/list_match.dart';
import '../../core/local/local_library.dart';
import '../../core/local/local_source.dart';
import '../../core/preferences/preferences.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/title_tile.dart';
import '../about/help.dart';
import '../lists/list_picker.dart';

/// The anime and manga in the person's own folders.
class LocalFilesPage extends ConsumerStatefulWidget {
  const LocalFilesPage({super.key});

  @override
  ConsumerState<LocalFilesPage> createState() => _LocalFilesPageState();
}

class _LocalFilesPageState extends ConsumerState<LocalFilesPage> {
  /// Null until the person chooses.
  MediaType? _type;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(localLibraryProvider.notifier).addFolder();
    } on Object catch (error) {
      if (context.mounted) showMessage(context, errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(localLibraryProvider);
    ref.watch(localMatcherProvider);
    final read = ref.watch(localReadProvider);
    void add() => _add(context, ref).ignore();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PageHeader(
              title: 'Local sources',
              back: true,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  ?switch (library.value) {
                    LocalLibrary(folders: [_, ...], :final scanning) =>
                      TextButton.icon(
                        onPressed: scanning
                            ? null
                            : () => ref
                                  .read(localLibraryProvider.notifier)
                                  .scan()
                                  .ignore(),
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                        label: Text(scanning ? 'Scanning…' : 'Scan again'),
                      ),
                    _ => null,
                  },
                  const HelpButton(HelpTopic.localSources),
                ],
              ),
            ),
            Expanded(
              child: AsyncView(
                value: library,
                loading: const TitleGridSkeleton(),
                data: (library) => library.folders.isEmpty
                    ? MessageView(
                        icon: Icons.folder_open_rounded,
                        title: 'Watch and read what you already have',
                        message:
                            'Choose the folder you keep it in. Each folder in '
                            'it is one title. Videos make it an anime. Folders '
                            'with pictures (JPG, PNG, WebP and others) or CBZ, '
                            'ZIP, CBR, RAR, EPUB, CB7, 7Z, CBT and TAR files '
                            'make it a manga.',
                        action: FilledButton(
                          onPressed: add,
                          child: const Text('Choose folder'),
                        ),
                      )
                    : _content(context, ref, library, read, add),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    LocalLibrary library,
    Map<String, int> read,
    VoidCallback add,
  ) {
    final kept = ref.read(preferencesProvider).get(Settings.mediaType);
    // The kind there is, when there is only one.
    final type =
        _type ??
        [
          kept,
          ...MediaType.values,
        ].firstWhere((t) => library.of(t).isNotEmpty, orElse: () => kept);
    final titles = library.of(type).toList();
    final anime = type == MediaType.anime;
    return RefreshIndicator(
      onRefresh: () => ref.read(localLibraryProvider.notifier).scan(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _Folders(library, onAdd: add)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 16),
              child: Align(
                child: PillSwitch(
                  options: {
                    for (final type in MediaType.values)
                      type: switch (library.of(type).length) {
                        0 => type == MediaType.anime ? 'Anime' : 'Manga',
                        final count =>
                          '${type == MediaType.anime ? 'Anime' : 'Manga'} $count',
                      },
                  },
                  optionWidth: 116,
                  value: type,
                  onChanged: (type) => setState(() => _type = type),
                ),
              ),
            ),
          ),
          if (titles.isEmpty)
            SliverToBoxAdapter(
              child: library.scanning
                  ? const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : MessageView(
                      icon: anime
                          ? Icons.movie_rounded
                          : Icons.menu_book_rounded,
                      title: anime ? 'No anime found' : 'No manga found',
                      message:
                          'Put each ${anime ? 'anime' : 'manga'} in a folder of '
                          'its own, then scan again.',
                    ),
            )
          else
            TitleGrid(
              key: ValueKey(type),
              count: titles.length,
              itemBuilder: (index) =>
                  _tile(context, library, titles[index], read),
            ),
          const SliverToBoxAdapter(child: BottomClearance()),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    LocalLibrary library,
    LocalTitle manga,
    Map<String, int> read,
  ) {
    final entry = localEntry(library, manga);
    final key = (sourceId: localSourceId, entryId: manga.id, type: manga.type);
    final flight = CoverFlight(
      from: 'files',
      id: key,
      title: entry.title,
      cover: entry.cover,
    );
    final count = manga.units.length;
    return TitleTile(
      flight: flight,
      badge: switch (read[manga.id] ?? 0) {
        0 => count == 1 ? null : '$count',
        final read when read == count =>
          manga.type == MediaType.anime ? 'Watched' : 'Read',
        final read => '$read of $count',
      },
      onTap: () => context.push(Routes.title(key), extra: flight),
      onLongPress: () => showListPicker(context, key, entry),
    );
  }
}

class _Folders extends ConsumerWidget {
  const _Folders(this.library, {required this.onAdd});

  final LocalLibrary library;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders = ref.watch(foldersProvider);
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final folder in library.folders)
                InputChip(
                  avatar: const Icon(Icons.folder_rounded, size: 18),
                  label: Text(folders.nameOf(folder)),
                  deleteButtonTooltipMessage: 'Remove this folder',
                  onDeleted: folders.isFixed
                      ? null
                      : () async {
                          if (!await confirm(
                            context,
                            title: 'Remove this folder?',
                            message:
                                'Its titles are not shown any more. The files '
                                'stay where they are.',
                            action: 'Remove',
                            icon: Icons.folder_off_rounded,
                          )) {
                            return;
                          }
                          await ref
                              .read(localLibraryProvider.notifier)
                              .removeFolder(folder);
                        },
                ),
              if (!folders.isFixed)
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add a folder'),
                  onPressed: onAdd,
                ),
            ],
          ),
        ),
        if (library.problem case final problem?)
          Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 14),
            child: Text(problem, style: TextStyle(color: colors.error)),
          ),
      ],
    );
  }
}
