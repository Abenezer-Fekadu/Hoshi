import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/category_repository.dart';
import '../../core/haptics.dart';
import '../../core/home_sections.dart';
import '../../core/preferences/preferences.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../lists/list_picker.dart';
import '../settings/pages/card_settings.dart' show PosterStylePicker;
import '../settings/settings_widgets.dart';

/// What there is to choose about Home.
enum HomeTab {
  parts('Parts'),
  titles('Titles'),
  look('Look');

  const HomeTab(this.label);

  final String label;
}

/// What the lists can leave out.
const homeFilters = [
  (Settings.homeOnlyNew, 'Only with something new'),
  (Settings.homeOnlyOngoing, 'Only what still goes on'),
];

/// Where people make Home their own.
Future<void> showArrangeHome(
  BuildContext context, {
  HomeTab tab = HomeTab.parts,
}) => showFloatingSheet<void>(
  context,
  title: 'Your Home',
  subtitle: 'What is on it, and how it looks',
  icon: Icons.dashboard_customize_rounded,
  builder: (_) => _Home(tab),
);

class _Home extends StatefulWidget {
  const _Home(this.tab);

  final HomeTab tab;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  late var _tab = widget.tab;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: PillSwitch(
          options: {for (final tab in HomeTab.values) tab: tab.label},
          optionWidth: 116,
          value: _tab,
          onChanged: (tab) => setState(() => _tab = tab),
        ),
      ),
      // As high for each, so that the tabs stay under the finger.
      Expanded(
        child: switch (_tab) {
          HomeTab.parts => const _Arrange(),
          HomeTab.titles => const _Titles(),
          HomeTab.look => const _Look(),
        },
      ),
    ],
  );
}

/// Which titles the lists have, and in which order.
class _Titles extends ConsumerWidget {
  const _Titles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.setting(Settings.listOrder);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Heading('Sort by'),
          for (final (one, icon, note) in const [
            (
              ListOrder.changed,
              Icons.schedule_rounded,
              'What you changed last comes first',
            ),
            (ListOrder.title, Icons.sort_by_alpha_rounded, 'From A to Z'),
            (ListOrder.score, Icons.star_rounded, 'Your best ones first'),
            (
              ListOrder.unseen,
              Icons.stacked_bar_chart_rounded,
              'The most episodes or chapters still to go',
            ),
          ])
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              leading: Icon(icon),
              title: Text(one.label),
              subtitle: Text(note),
              selected: one == order,
              trailing: one == order ? const Icon(Icons.check_rounded) : null,
              onTap: () => ref.change(Settings.listOrder, one),
            ),
          const _Heading('Show'),
          for (final (toggle, label) in homeFilters)
            ToggleRow(
              toggle,
              label,
              icon: toggle == Settings.homeOnlyNew
                  ? Icons.fiber_new_rounded
                  : Icons.podcasts_rounded,
              subtitle: toggle == Settings.homeOnlyNew
                  ? 'Hides what you are up to date with'
                  : 'Hides what has ended',
            ),
          const _Note('Completed and dropped titles are always there.'),
        ],
      ),
    );
  }
}

/// How the titles look. This counts for all of the app.
class _Look extends ConsumerWidget {
  const _Look();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    const columns = Settings.posterColumns;
    final chosen = ref.setting(columns);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Heading('Posters'),
          const PosterStylePicker(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'In a row of a grid',
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                Text(
                  chosen == 0 ? 'As many as fit' : '${chosen.round()}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Slider(
              value: columns.options.indexOf(chosen).toDouble(),
              max: columns.options.length - 1,
              divisions: columns.options.length - 1,
              semanticFormatterCallback: (at) => at == 0
                  ? 'As many as fit'
                  : '${columns.options[at.round()].round()} in a row',
              onChanged: (at) =>
                  ref.change(columns, columns.options[at.round()]),
            ),
          ),
          PillRow(Settings.posterSize, 'Size in rows', {
            for (final size in PosterSize.values) size: size.label,
          }, icon: Icons.photo_size_select_large_rounded),
          const _Heading('On the posters'),
          const ToggleRow(
            Settings.posterBadges,
            'How far you are',
            icon: Icons.donut_large_rounded,
          ),
          const ToggleRow(
            Settings.showCountUp,
            'A button for the next one',
            icon: Icons.plus_one_rounded,
          ),
          const ToggleRow(
            Settings.posterHearts,
            'A heart on favourites',
            icon: Icons.favorite_rounded,
          ),
          const _Heading('On Home'),
          const ToggleRow(
            Settings.homeCounts,
            'How many titles a list has',
            icon: Icons.numbers_rounded,
          ),
          const ToggleRow(
            Settings.showStories,
            'Stories',
            icon: Icons.amp_stories_rounded,
            subtitle: 'What the people you follow at AniList did lately',
          ),
          const _Note(
            'The posters look like this everywhere in Hoshi. There is more '
            'under Settings, Appearance, Cards.',
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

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
          }, icon: Icons.view_agenda_rounded),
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
            subtitle: section == HomeSection.explore
                ? const Text('From AniList and your first extension')
                : section.custom != null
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
