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
    return SettingsScaffold(
      title: 'Library',
      help: HelpTopic.home,
      children: [
        SettingsSection(
          'Home and lists',
          [
            LinkRow(
              'Your Home',
              subtitle: 'What is on it, and how it looks',
              onTap: () => showArrangeHome(context),
            ),
            PillRow(Settings.homeLayout, 'Show lists as', {
              for (final layout in HomeLayout.values) layout: layout.label,
            }),
            PillRow(Settings.listOrder, 'Titles by', {
              for (final order in ListOrder.values) order: order.label,
            }),
            LinkRow(
              'New category',
              subtitle: switch (lists.length) {
                0 => 'Your own groups of titles, on this device',
                1 => 'You have 1',
                final count => 'You have $count',
              },
              icon: Icons.add_rounded,
              onTap: () async {
                final name = await askListName(context);
                if (name != null) {
                  await ref.read(categoryRepositoryProvider).create(name);
                }
              },
            ),
            LinkRow(
              'Favourites',
              subtitle: switch (ref.watch(favouritesProvider).value?.length) {
                null || 0 => 'Titles, characters and people you love',
                1 => 'You have 1',
                final count => 'You have $count',
              },
              onTap: () => context.push(Routes.favourites),
            ),
            if (ref.watch(favouriteKeeperProvider) case final found?)
              ToggleRow(
                Settings.shareFavourites,
                'Favourites at ${found.tracker.name} too',
                subtitle:
                    'Hearts go both ways. Everybody can see them on your '
                    'profile there',
              ),
            const ToggleRow(
              Settings.showStories,
              'Stories on Home',
              subtitle: 'What the people you follow at AniList did lately',
            ),
            const ToggleRow(
              Settings.showCountUp,
              'Next episode on posters',
              subtitle:
                  'A button that marks the next episode or chapter as '
                  'watched or read',
            ),
          ],
          note:
              'Categories take any title, also from extensions, and need no '
              'account. Fill them on the page of a title, or by holding a '
              'poster.',
        ),
        SettingsSection(
          'Local sources',
          [
            LinkRow(
              'Manga on this device',
              subtitle: 'Read CBZ, ZIP, CBR and other files from a folder',
              onTap: () => context.push(Routes.files),
            ),
            const ToggleRow(
              Settings.catalogueCovers,
              'Original covers',
              subtitle: 'From AniList, instead of the first page of a chapter',
            ),
          ],
          note:
              'Hoshi looks for the name of the folder. Where that finds '
              'nothing or the wrong one, link the manga to AniList on its page, '
              'or put a cover.jpg into its folder.',
        ),
        SettingsSection('Episodes and chapters', [
          for (final media in MediaType.values)
            PillRow(
              Settings.layout(media),
              media == MediaType.anime
                  ? 'Show episodes as'
                  : 'Show chapters as',
              {for (final layout in UnitLayout.values) layout: layout.label},
            ),
          for (final (swipe, title) in [
            (Settings.swipeRight, 'Slide to the right'),
            (Settings.swipeLeft, 'Slide to the left'),
          ])
            ControlRow(
              title: title,
              child: DropdownButton<UnitSwipe>(
                value: ref.setting(swipe),
                underline: const SizedBox.shrink(),
                borderRadius: BorderRadius.circular(18),
                items: [
                  for (final value in UnitSwipe.values)
                    DropdownMenuItem(value: value, child: Text(value.label)),
                ],
                onChanged: (value) =>
                    value == null ? null : ref.change(swipe, value),
              ),
            ),
        ], note: 'Hold an episode or chapter for everything else you can do.'),
      ],
    );
  }
}
