import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart' show CatalogMedia, Tracker;

import '../../core/category_repository.dart';
import '../../core/database/database.dart' show catalogueId;
import '../../core/haptics.dart';
import '../../core/library_repository.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/favourites.dart';
import '../../core/tracking/links.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/motion.dart';
import '../accounts/sign_in_sheet.dart';
import '../favourites/favourite_button.dart';

/// How a title of the catalogue is kept on this device.
(TitleKey, MediaEntry) keptMedia(CatalogMedia media, String title) => (
  (sourceId: catalogueId, entryId: '${media.ids.anilist}', type: media.type),
  MediaEntry(
    id: '${media.ids.anilist}',
    type: media.type,
    title: title,
    cover: media.cover,
  ),
);

/// Lets the person put a title in lists of their own. [connect] is offered as
/// well, for a title that could be tracked there.
Future<void> showListPicker(
  BuildContext context,
  TitleKey key,
  MediaEntry entry, {
  Tracker? connect,
}) => showFloatingSheet<void>(
  context,
  title: 'Categories',
  subtitle: entry.title,
  icon: Icons.folder_rounded,
  cover: entry.cover,
  builder: (_) => _Picker(key, entry, connect),
);

class _Picker extends ConsumerWidget {
  const _Picker(this.titleKey, this.entry, this.connect);

  final TitleKey titleKey;
  final MediaEntry entry;
  final Tracker? connect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(categoriesProvider).value ?? const [];
    final members = ref.watch(categoryMembersProvider).value ?? const {};
    final repository = ref.watch(categoryRepositoryProvider);
    final library = ref.watch(libraryRepositoryProvider);
    final member = (sourceId: titleKey.sourceId, entryId: titleKey.entryId);
    final saved =
        ref.watch(savedTitleProvider(titleKey)).value?.savedAt != null;

    Future<void> put(int list, bool inside) async {
      Haptics.choose();
      // The list needs its name and cover.
      await library.remember(titleKey, entry);
      await repository.put(member, list, inside: inside);
    }

    final linked = ref.watch(linkProvider(titleKey)).value?.anilistId;
    final favourite = titleKey.sourceId == catalogueId
        ? int.parse(titleKey.entryId)
        : linked;
    final rows = [
      if (favourite != null)
        FavouriteRow(
          favouriteMedia(titleKey.type, favourite),
          name: entry.title,
          cover: entry.cover,
          padding: const EdgeInsets.fromLTRB(24, 0, 16, 0),
        ),
      if (titleKey.sourceId != catalogueId)
        _ListRow(
          icon: Icons.bookmark_rounded,
          name: 'Saved on this device',
          count: null,
          inside: saved,
          onChanged: (inside) => library.setSaved(titleKey, entry, inside),
        ),
      for (final list in lists)
        _ListRow(
          icon: Icons.folder_rounded,
          name: list.name,
          count: members[list.id]?.length ?? 0,
          inside: members[list.id]?.contains(member) ?? false,
          onChanged: (inside) => put(list.id, inside),
          menu: ListMenu(list.id, list.name),
        ),
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        leading: const Icon(Icons.add_rounded),
        title: const Text('New category'),
        onTap: () async {
          final name = await askListName(context);
          if (name != null) await put(await repository.create(name), true);
        },
      ),
      if (connect case final tracker?)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          leading: const Icon(Icons.stars_rounded),
          title: Text('Track it on ${tracker.name}'),
          subtitle: const Text('Counts what you watch and read'),
          onTap: () => showSignIn(context, tracker),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 20),
        child: Text(
          'Categories stay on this device and in its backups. They work '
          'without an account.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    ];
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      children: [
        for (final (index, row) in rows.indexed)
          Entrance(index: index + 2, child: row),
      ],
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.icon,
    required this.name,
    required this.count,
    required this.inside,
    required this.onChanged,
    this.menu,
  });

  final Widget? menu;
  final IconData icon;
  final String name;
  final int? count;
  final bool inside;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final row = CheckboxListTile(
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 16, 0),
      secondary: Icon(
        icon,
        color: inside ? colors.primary : colors.onSurfaceVariant,
      ),
      title: Text(name),
      subtitle: count == null ? null : Text(titleCount(count!)),
      value: inside,
      onChanged: (inside) => onChanged(inside!),
    );
    if (menu == null) return row;
    return Row(
      children: [
        Expanded(child: row),
        menu!,
        const SizedBox(width: 8),
      ],
    );
  }
}

String titleCount(int count) => count == 1 ? '1 title' : '$count titles';

/// Returns a name that is not empty, or null.
Future<String?> askListName(BuildContext context, {String? current}) =>
    showFloatingSheet<String>(
      context,
      title: current == null ? 'New category' : 'Rename category',
      subtitle: current == null ? 'Only on this device' : null,
      icon: current == null
          ? Icons.create_new_folder_rounded
          : Icons.edit_rounded,
      builder: (_) => _NameForm(current),
    );

class _NameForm extends StatefulWidget {
  const _NameForm(this.current);

  final String? current;

  @override
  State<_NameForm> createState() => _NameFormState();
}

class _NameFormState extends State<_NameForm> {
  static const _ideas = ['Weekend', 'With friends', 'Comfort', 'Classics'];

  late final _name = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) => SheetBody(
    actions: [
      FilledButton(
        onPressed: _done,
        child: Text(widget.current == null ? 'Create' : 'Rename'),
      ),
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Name'),
          onSubmitted: (_) => _done(),
        ),
        if (widget.current == null)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final idea in _ideas)
                ActionChip(
                  label: Text(idea),
                  onPressed: () => _name.text = idea,
                ),
            ],
          ),
      ],
    ),
  );
}

/// Renames or deletes a category.
class ListMenu extends ConsumerWidget {
  const ListMenu(this.id, this.name, {super.key});

  final int id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<void>(
    tooltip: 'Change $name',
    icon: const Icon(Icons.more_vert_rounded),
    itemBuilder: (_) => [
      PopupMenuItem(
        child: const Text('Rename'),
        onTap: () async {
          final repository = ref.read(categoryRepositoryProvider);
          final changed = await askListName(context, current: name);
          if (changed != null) await repository.rename(id, changed);
        },
      ),
      PopupMenuItem(
        child: const Text('Delete'),
        onTap: () async {
          final repository = ref.read(categoryRepositoryProvider);
          if (await confirm(
            context,
            title: 'Delete $name?',
            message: 'The titles in it stay where else they are.',
            action: 'Delete',
            icon: Icons.delete_rounded,
            danger: true,
          )) {
            await repository.delete(id);
          }
        },
      ),
    ],
  );
}
