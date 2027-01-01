import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../../app/router.dart';
import '../../../core/category_repository.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/tracking/favourites.dart';
import '../../about/help.dart';
import '../../home/arrange_sheet.dart';
import '../../lists/list_picker.dart';
import '../settings_widgets.dart';

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(categoriesProvider).value ?? const [];
    return SettingsScaffold.parts(
      title: 'Library',
      help: HelpTopic.home,
      parts: {
        'Home': [
          SettingsSection('Home', [
            LinkRow(
              'Arrange Home',
              icon: Icons.dashboard_customize_rounded,
              subtitle: 'What is on it, and in which order',
              onTap: () => showArrangeHome(context),
            ),
            PillRow(Settings.homeLayout, 'Show lists as', {
              for (final layout in HomeLayout.values) layout: layout.label,
            }, icon: Icons.view_agenda_rounded),
            PillRow(Settings.listOrder, 'Titles by', {
              for (final order in ListOrder.values) order: order.label,
            }, icon: Icons.sort_rounded),
            const ToggleRow(
              Settings.showStories,
              'Stories',
              icon: Icons.amp_stories_rounded,
              subtitle: 'From the people you follow at AniList',
            ),
          ]),
          SettingsSection(
            'Your own',
            [
              LinkRow(
                'New category',
                icon: Icons.create_new_folder_rounded,
                subtitle: switch (lists.length) {
                  0 => 'Groups of titles, on this device',
                  1 => 'You have 1',
                  final count => 'You have $count',
                },
                trailing: Icons.add_rounded,
                onTap: () async {
                  final name = await askListName(context);
                  if (name != null) {
                    await ref.read(categoryRepositoryProvider).create(name);
                  }
                },
              ),
              LinkRow(
                'Favourites',
                icon: Icons.favorite_rounded,
                subtitle: switch (ref.watch(favouritesProvider).value?.length) {
                  null || 0 => 'Titles, characters and people',
                  1 => 'You have 1',
                  final count => 'You have $count',
                },
                onTap: () => context.push(Routes.favourites),
              ),
              if (ref.watch(favouriteKeeperProvider) case final found?)
                ToggleRow(
                  Settings.shareFavourites,
                  'Also at ${found.tracker.name}',
                  icon: Icons.public_rounded,
                  subtitle: 'Everybody can see your favourites there',
                ),
            ],
            note:
                'Categories take any title, also from extensions, and need no '
                'account. Fill them on the page of a title, or by holding a '
                'poster. Hearts go both ways between Hoshi and AniList.',
          ),
        ],
        'Titles': [
          SettingsSection(
            'Episodes and chapters',
            [
              for (final media in MediaType.values)
                PillRow(
                  Settings.layout(media),
                  media == MediaType.anime ? 'Episodes' : 'Chapters',
                  {
                    for (final layout in UnitLayout.values)
                      layout: layout.label,
                  },
                  icon: media == MediaType.anime
                      ? Icons.smart_display_rounded
                      : Icons.auto_stories_rounded,
                ),
              for (final (swipe, title, icon) in [
                (
                  Settings.swipeRight,
                  'Slide to the right',
                  Icons.swipe_right_rounded,
                ),
                (
                  Settings.swipeLeft,
                  'Slide to the left',
                  Icons.swipe_left_rounded,
                ),
              ])
                ControlRow(
                  title: title,
                  icon: icon,
                  child: DropdownButton<UnitSwipe>(
                    value: ref.setting(swipe),
                    underline: const SizedBox.shrink(),
                    borderRadius: BorderRadius.circular(18),
                    items: [
                      for (final value in UnitSwipe.values)
                        DropdownMenuItem(
                          value: value,
                          child: Text(value.label),
                        ),
                    ],
                    onChanged: (value) =>
                        value == null ? null : ref.change(swipe, value),
                  ),
                ),
            ],
            note: 'Hold an episode or chapter for everything else you can do.',
          ),
          SettingsSection(
            'Files on this device',
            [
              LinkRow(
                'Manga',
                icon: Icons.folder_open_rounded,
                subtitle: 'CBZ, ZIP, CBR and more, from a folder',
                onTap: () => context.push(Routes.files),
              ),
              const ToggleRow(
                Settings.catalogueCovers,
                'Original covers',
                icon: Icons.image_rounded,
                subtitle: 'From AniList, instead of the first page',
              ),
            ],
            note:
                'Hoshi looks for the name of the folder. Where that finds '
                'nothing or the wrong one, link the manga to AniList on its page, '
                'or put a cover.jpg into its folder.',
          ),
        ],
      },
    );
  }
}
