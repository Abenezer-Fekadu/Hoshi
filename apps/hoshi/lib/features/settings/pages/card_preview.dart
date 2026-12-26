import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart' show ListItem;

import '../../../app/theme.dart';
import '../../../core/tracking/catalogue_providers.dart';
import '../../../core/tracking/my_list.dart';
import '../../../core/widgets/cover_flight.dart';
import '../../../core/widgets/title_tile.dart';

/// Three posters that change along with the settings below them, from the
/// person's own list if there is one.
class CardPreview extends ConsumerWidget {
  const CardPreview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nameOf = ref.watch(titleOfProvider);
    final mine = [
      for (final type in MediaType.values)
        for (final item
            in ref.watch(myListProvider(type)).value ?? const <ListItem>[])
          item.media,
    ].take(3).toList();
    final width = isWide(context) ? 132.0 : 104.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 4),
      child: IgnorePointer(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 14,
          children: [
            for (final (index, name) in const [
              'First light',
              'The long way home',
              'Paper moons',
            ].indexed)
              Flexible(
                child: SizedBox(
                  width: width,
                  height: width * 1.5 + titleTileLabel(context),
                  child: TitleTile(
                    flight: CoverFlight(
                      from: 'preview',
                      id: '$index',
                      title: index < mine.length ? nameOf(mine[index]) : name,
                      cover: index < mine.length ? mine[index].cover : null,
                    ),
                    badge: index == 2 ? null : '${index * 4 + 3} / 12',
                    progress: index == 2 ? null : (index * 4 + 3) / 12,
                    isFavourite: index == 1,
                    onTap: () {},
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
