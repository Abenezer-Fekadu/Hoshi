import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaEntry, MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../core/category_repository.dart';
import '../../core/database/database.dart';
import '../../core/home_sections.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/favourites.dart';
import '../../core/tracking/list_order.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/title_tile.dart';
import '../favourites/favourites_page.dart';
import '../media/media_tile.dart';
import 'list_picker.dart';

/// The posters of one part of Home, built when they come into view.
typedef SectionTitles = ({int count, Widget Function(int index) tile});

/// [from] names the page, as in [CoverFlight.from].
SectionTitles titlesOf(
  WidgetRef ref,
  HomeSection section,
  MediaType type, {
  required String from,
}) {
  // A title can be in several sections of one page.
  final place = '$from-${section.id}';
  final tracked = ref.watch(myListProvider(type)).value ?? const <ListItem>[];

  if (section.status != null || section.custom != null) {
    final onlyNew = ref.setting(Settings.homeOnlyNew);
    final onlyOngoing = ref.setting(Settings.homeOnlyOngoing);
    final items = inOrder(
      ref.setting(Settings.listOrder),
      tracked.where(
        (item) =>
            (section.custom == null
                ? item.entry.status == section.status
                : item.customLists.contains(section.custom)) &&
            isShown(item, onlyNew: onlyNew, onlyOngoing: onlyOngoing),
      ),
      ref.watch(titleOfProvider),
    );
    return (
      count: items.length,
      tile: (index) => ListItemTile(items[index], from: place),
    );
  }

  if (section.list case final list?) {
    final byId = {for (final item in tracked) item.media.ids.anilist: item};
    final kept = [
      for (final title
          in ref.watch(categoryTitlesProvider).value?[list] ??
              const <SavedTitle>[])
        if (title.type == type) title,
    ];
    final known = {
      for (final title in kept)
        if (title.sourceId == catalogueId) title.entryId,
    };
    final tiles = <Widget Function()>[
      for (final title in kept)
        () => switch (title.sourceId == catalogueId
            ? byId[int.parse(title.entryId)]
            : null) {
          final item? => ListItemTile(item, from: place),
          null => SavedTile(title, from: place),
        },
      // Before version 0.3 only the number of these was kept.
      for (final member
          in ref.watch(categoryMembersProvider).value?[list] ??
              const <CategoryMember>{})
        if (member.sourceId == catalogueId && !known.contains(member.entryId))
          if (byId[int.parse(member.entryId)] case final item?)
            () => ListItemTile(item, from: place),
    ];
    return (count: tiles.length, tile: (index) => tiles[index]());
  }

  if (section == HomeSection.favourites) {
    final kind = favouriteMedia(type, 0).kind;
    final loved = [
      for (final one
          in ref.watch(favouritesProvider).value ?? const <SavedFavourite>[])
        if (one.kind == kind) one,
    ];
    return (
      count: loved.length,
      tile: (index) => FavouriteTile(loved[index], from: place),
    );
  }

  final saved = section == HomeSection.saved
      ? ref.watch(libraryProvider(type)).value ?? const <SavedTitle>[]
      : const <SavedTitle>[];
  return (
    count: saved.length,
    tile: (index) => SavedTile(saved[index], from: place),
  );
}

/// A title that is known from this device alone. Hold it to change its lists.
class SavedTile extends StatelessWidget {
  const SavedTile(this.title, {super.key, required this.from});

  final SavedTitle title;
  final String from;

  @override
  Widget build(BuildContext context) {
    final flight = CoverFlight(
      from: from,
      id: title.key,
      title: title.name,
      cover: title.cover,
    );
    return TitleTile(
      flight: flight,
      onLongPress: () => showListPicker(
        context,
        title.key,
        MediaEntry(
          id: title.entryId,
          type: title.type,
          title: title.name,
          cover: title.cover,
        ),
      ),
      onTap: () => context.push(
        title.sourceId == catalogueId
            ? Routes.media(title.type, int.parse(title.entryId))
            : Routes.title(title.key),
        extra: flight,
      ),
    );
  }
}
