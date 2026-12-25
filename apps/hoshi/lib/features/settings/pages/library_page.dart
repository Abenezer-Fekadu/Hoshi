import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../../app/router.dart';
import '../../../core/category_repository.dart';
import '../../../core/preferences/preferences.dart';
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
      children: [
        SettingsSection(
          'Home and lists',
          [
            LinkRow(
              'Arrange Home',
              subtitle: 'Which lists you see, and in which order',
              onTap: () => showArrangeHome(context),
            ),
            PillRow(Settings.homeLayout, 'Show lists as', {
              for (final layout in HomeLayout.values) layout: layout.label,
            }),
            PillRow(Settings.listOrder, 'Titles by', {
              for (final order in ListOrder.values) order: order.label,
            }),
            LinkRow(
              'New list',
              subtitle: switch (lists.length) {
                0 => 'Your own, on this device',
                1 => 'You have 1 of your own',
                final count => 'You have $count of your own',
              },
              icon: Icons.add_rounded,
              onTap: () async {
                final name = await askListName(context);
                if (name != null) {
                  await ref.read(categoryRepositoryProvider).create(name);
                }
              },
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
              'Your own lists take any title, also from extensions, and need '
              'no account. Fill them with the folder button on the page of a '
              'title, or by holding a poster.',
        ),
        SettingsSection('My files', [
          LinkRow(
            'Manga on this device',
            subtitle: 'Read CBZ, ZIP, CBR and other files from a folder',
            onTap: () => context.push(Routes.files),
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
