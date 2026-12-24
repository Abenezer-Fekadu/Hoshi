import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/title_tile.dart';
import 'list_editor.dart';
import 'quick_track.dart';

/// The poster of a catalogue title, marked when it is on the person's list.
class MediaTile extends ConsumerWidget {
  const MediaTile(this.media, {super.key, required this.from, this.caption});

  final CatalogMedia media;

  /// Names the list this is in; see [CoverFlight.from].
  final String from;

  /// Shown on the cover in place of the status.
  final String? caption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(
      listEntryProvider((type: media.type, id: media.ids.anilist)),
    );
    final flight = flightOf(ref, media, from);
    return TitleTile(
      flight: flight,
      onLongPress: () => editListEntry(context, ref, media, flight.title),
      badge: caption ?? entry?.status.label(media.type),
      onTap: () => context.push(
        Routes.media(media.type, media.ids.anilist),
        extra: flight,
      ),
    );
  }
}

/// A title on the person's list, with how far they are.
class ListItemTile extends ConsumerWidget {
  const ListItemTile(this.item, {super.key, required this.from});

  final ListItem item;
  final String from;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ListItem(:media, :entry) = item;
    final flight = flightOf(ref, media, from);
    final total = media.unitCount;
    final out = releasedUnits(media);
    final behind = out == null ? 0 : out - entry.progress;
    final active =
        entry.status == ListStatus.current ||
        entry.status == ListStatus.repeating ||
        entry.status == ListStatus.paused;
    return TitleTile(
      flight: flight,
      onLongPress: () => editListEntry(context, ref, media, flight.title),
      corner: ref.setting(Settings.showCountUp) && active && canCountUp(item)
          ? CountUpButton(item)
          : null,
      badge: !active
          ? null
          : behind > 0 && media.status == AiringStatus.releasing
          ? '$behind new'
          : total == null
          ? '${media.type == MediaType.anime ? 'Ep.' : 'Ch.'} ${entry.progress}'
          : '${entry.progress} of $total',
      progress: active && total != null ? entry.progress / total : null,
      onTap: () => context.push(
        Routes.media(media.type, media.ids.anilist),
        extra: flight,
      ),
    );
  }
}

/// How many episodes are out while a show is running, if that is known.
int? releasedUnits(CatalogMedia media) =>
    media.next == null ? null : media.next!.number - 1;

CoverFlight flightOf(WidgetRef ref, CatalogMedia media, String from) =>
    CoverFlight(
      from: from,
      id: media.ids.anilist,
      title: ref.watch(titleOfProvider)(media),
      cover: media.cover,
    );
