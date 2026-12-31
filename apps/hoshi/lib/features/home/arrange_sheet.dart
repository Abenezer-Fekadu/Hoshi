import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/category_repository.dart';
import '../../core/haptics.dart';
import '../../core/home_sections.dart';
import '../../core/preferences/preferences.dart';
import '../../core/widgets/floating_sheet.dart';
import '../lists/list_picker.dart';
import '../settings/settings_widgets.dart';

/// Where people choose what is on Home, and in which order.
Future<void> showArrangeHome(BuildContext context) => showFloatingSheet<void>(
  context,
  title: 'Arrange Home',
  subtitle: 'Drag to reorder, switch off the rest',
  icon: Icons.dashboard_customize_rounded,
  builder: (_) => const _Arrange(),
);

class _Arrange extends ConsumerWidget {
  const _Arrange();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parts = ref.watch(homePartsProvider);
    final type = ref.setting(Settings.mediaType);
    final colors = Theme.of(context).colorScheme;
    void save(List<HomePart> parts) => ref.change(Settings.homeParts, [
      for (final (:section, :shown) in parts) (id: section.id, shown: shown),
      // Those for the other kind of title, which are not here now.
      for (final part in ref.read(preferencesProvider).get(Settings.homeParts))
        if (part.id.startsWith(HomeSection.customPrefix) &&
            parts.every((other) => other.section.id != part.id))
          part,
    ]);

    return ReorderableListView(
      shrinkWrap: true,
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: 16),
      proxyDecorator: (child, _, _) => Material(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        elevation: 6,
        child: child,
      ),
      onReorderStart: (_) => Haptics.choose(),
      onReorderItem: (from, to) {
        final moved = [...parts];
        moved.insert(to, moved.removeAt(from));
        save(moved);
      },
      header: Column(
        children: [
          PillRow(Settings.homeLayout, 'Show lists as', {
            for (final layout in HomeLayout.values) layout: layout.label,
          }),
          PillRow(Settings.listOrder, 'Titles by', {
            for (final order in ListOrder.values) order: order.label,
          }, width: 72),
          const Divider(),
        ],
      ),
      footer: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        leading: const Icon(Icons.add_rounded),
        title: const Text('New category'),
        subtitle: const Text('Fill it on the page of any title'),
        onTap: () async {
          final name = await askListName(context);
          if (name != null) {
            await ref.read(categoryRepositoryProvider).create(name);
          }
        },
      ),
      children: [
        for (final (index, (:section, :shown)) in parts.indexed)
          ListTile(
            key: ValueKey(section.id),
            contentPadding: const EdgeInsets.only(left: 8, right: 12),
            horizontalTitleGap: 4,
            leading: ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(
                  Icons.drag_indicator_rounded,
                  semanticLabel: 'Move ${section.label(type)}',
                ),
              ),
            ),
            title: Text(
              section.label(type),
              style: TextStyle(color: shown ? null : colors.onSurfaceVariant),
            ),
            subtitle: section.custom != null
                ? const Text('Your list at AniList')
                : section.list == null
                ? null
                : const Text('On this device'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (section.list case final list?)
                  ListMenu(list, section.label(type)),
                Switch(
                  value: shown,
                  onChanged: (on) => save([
                    for (final part in parts)
                      part.section == section
                          ? (section: section, shown: on)
                          : part,
                  ]),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
