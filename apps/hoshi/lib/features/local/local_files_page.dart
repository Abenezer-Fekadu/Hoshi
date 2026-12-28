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
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/title_tile.dart';
import '../lists/list_picker.dart';

/// The manga in the person's own folders.
class LocalFilesPage extends ConsumerWidget {
  const LocalFilesPage({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(localLibraryProvider.notifier).addFolder();
    } on Object catch (error) {
      if (context.mounted) showMessage(context, errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
              trailing: switch (library.value) {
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
            ),
            Expanded(
              child: AsyncView(
                value: library,
                loading: const TitleGridSkeleton(),
                data: (library) => library.folders.isEmpty
                    ? MessageView(
                        icon: Icons.folder_open_rounded,
                        title: 'Read manga you already have',
                        message:
                            'Choose the folder you keep it in. Each folder in '
                            'it is a manga, with a CBZ, ZIP, CBR, RAR, CB7, 7Z, '
                            'CBT or TAR file or a folder with pictures for '
                            'each chapter.',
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
  ) => RefreshIndicator(
    onRefresh: () => ref.read(localLibraryProvider.notifier).scan(),
    child: CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(child: _Folders(library, onAdd: add)),
        if (library.titles.isEmpty)
          SliverToBoxAdapter(
            child: library.scanning
                ? const Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : const MessageView(
                    icon: Icons.menu_book_rounded,
                    title: 'No manga found',
                    message:
                        'Put each manga in a folder of its own, then scan '
                        'again.',
                  ),
          )
        else
          TitleGrid(
            count: library.titles.length,
            itemBuilder: (index) =>
                _tile(context, library, library.titles[index], read),
          ),
        const SliverToBoxAdapter(child: BottomClearance()),
      ],
    ),
  );

  Widget _tile(
    BuildContext context,
    LocalLibrary library,
    LocalManga manga,
    Map<String, int> read,
  ) {
    final entry = localEntry(library, manga);
    final key = (
      sourceId: localSourceId,
      entryId: manga.name,
      type: MediaType.manga,
    );
    final flight = CoverFlight(
      from: 'files',
      id: key,
      title: entry.title,
      cover: entry.cover,
    );
    final count = manga.units.length;
    return TitleTile(
      flight: flight,
      badge: switch (read[manga.name] ?? 0) {
        0 => count == 1 ? null : '$count',
        final read => read == count ? 'Read' : '$read of $count',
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
                                'Its manga are not shown any more. The files '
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
