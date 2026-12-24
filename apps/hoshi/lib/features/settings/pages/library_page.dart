import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart' show ListStatus;

import '../../../core/category_repository.dart';
import '../../../core/preferences/preferences.dart';
import '../../categories/category_sheet.dart';
import '../settings_widgets.dart';

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(preferencesProvider).get(Settings.homeLists);
    final type = ref.setting(Settings.mediaType);
    return SettingsScaffold(
      title: 'Library',
      children: [
        const _Categories(),
        SettingsSection('Home', [
          ControlRow(
            title: 'Lists on Home',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final status in ListStatus.values)
                  FilterChip(
                    label: Text(status.label(type)),
                    showCheckmark: false,
                    selected: shown.contains(status),
                    onSelected: (on) => ref.change(Settings.homeLists, {
                      for (final other in ListStatus.values)
                        if (other == status ? on : shown.contains(other)) other,
                    }),
                  ),
              ],
            ),
          ),
          PillRow(Settings.listOrder, 'Order', {
            for (final order in ListOrder.values) order: order.label,
          }),
          const ToggleRow(
            Settings.showCountUp,
            'Plus button on posters',
            subtitle: 'Counts an episode or chapter without opening the title',
          ),
        ]),
        SettingsSection('Episodes and chapters', [
          for (final media in MediaType.values)
            PillRow(
              Settings.layout(media),
              media == MediaType.anime
                  ? 'Show episodes as'
                  : 'Show chapters as',
              {for (final layout in UnitLayout.values) layout: layout.label},
            ),
        ]),
      ],
    );
  }
}

class _Categories extends ConsumerWidget {
  const _Categories();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final members = ref.watch(categoryMembersProvider).value ?? const {};
    final repository = ref.watch(categoryRepositoryProvider);
    return SettingsSection(
      'Categories',
      [
        if (categories.isNotEmpty)
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (from, to) {
              final ids = [for (final category in categories) category.id];
              ids.insert(to, ids.removeAt(from));
              repository.reorder(ids);
            },
            children: [
              for (final (index, category) in categories.indexed)
                ListTile(
                  key: ValueKey(category.id),
                  contentPadding: const EdgeInsets.only(left: 8, right: 4),
                  leading: ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.drag_indicator_rounded),
                    ),
                  ),
                  title: Text(category.name),
                  subtitle: Text(switch (members[category.id]?.length ?? 0) {
                    1 => '1 title',
                    final count => '$count titles',
                  }),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Rename ${category.name}',
                        icon: const Icon(Icons.edit_rounded, size: 20),
                        onPressed: () async {
                          final name = await askCategoryName(
                            context,
                            current: category.name,
                          );
                          if (name != null) {
                            await repository.rename(category.id, name);
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Delete ${category.name}',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () async {
                          if (await confirm(
                            context,
                            title: 'Delete ${category.name}?',
                            message: 'The titles in it are kept.',
                            action: 'Delete',
                          )) {
                            await repository.delete(category.id);
                          }
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ListTile(
          leading: const Icon(Icons.add_rounded),
          title: const Text('New category'),
          onTap: () async {
            final name = await askCategoryName(context);
            if (name != null) await repository.create(name);
          },
        ),
      ],
      note:
          'Categories are groups of your own, for anime and manga together. '
          'Put a title in one with the folder button on its page, and choose '
          'one on Home to see only those.',
    );
  }
}
