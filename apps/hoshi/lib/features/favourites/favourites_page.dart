import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/favourites.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../../core/widgets/title_tile.dart';
import '../media/media_tile.dart';
import 'favourite_button.dart';

/// Every favourite: titles, characters and the people behind them.
class FavouritesPage extends ConsumerStatefulWidget {
  const FavouritesPage({super.key});

  @override
  ConsumerState<FavouritesPage> createState() => _FavouritesPageState();
}

class _FavouritesPageState extends ConsumerState<FavouritesPage> {
  /// Null until the person chooses.
  FavouriteKind? _kind;

  @override
  void initState() {
    super.initState();
    // What is here is shown at once, whatever comes of this.
    ref.read(favouriteSyncProvider).pull().catchError((Object _) {});
  }

  Future<void> _refresh() async {
    try {
      await ref.read(favouriteSyncProvider).pull(force: true);
    } on Object catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(favouritesProvider);
    final all = value.value ?? const <SavedFavourite>[];
    final kind =
        _kind ??
        (ref.setting(Settings.mediaType) == MediaType.manga
            ? FavouriteKind.manga
            : FavouriteKind.anime);
    final shown = [
      for (final one in all)
        if (one.kind == kind) one,
    ];
    final here = all.where((one) => one.state == FavouriteState.here).length;
    final at = ref.watch(sharedWithProvider);
    return Scaffold(
      body: Stack(
        children: [
          PageWash(cover: shown.firstOrNull?.cover),
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const PageHeader(title: 'Favourites', back: true),
                Padding(
                  padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 14),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PillSwitch(
                      options: const {
                        FavouriteKind.anime: 'Anime',
                        FavouriteKind.manga: 'Manga',
                        FavouriteKind.character: 'Characters',
                        FavouriteKind.staff: 'People',
                      },
                      optionWidth: 92,
                      value: kind,
                      onChanged: (kind) => setState(() => _kind = kind),
                    ),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _refresh,
                    child: AsyncView(
                      value: value,
                      data: (_) => CustomScrollView(
                        key: ValueKey(kind),
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          if (at != null && here > 0)
                            SliverToBoxAdapter(child: _OnlyHere(here, at)),
                          if (shown.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: _empty(kind),
                            )
                          else
                            TitleGrid(
                              count: shown.length,
                              itemBuilder: (index) => FavouriteTile(
                                shown[index],
                                from: 'favourites',
                              ),
                            ),
                          const SliverToBoxAdapter(child: BottomClearance()),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(FavouriteKind kind) => MessageView(
    icon: Icons.favorite_rounded,
    title: 'Nothing here yet',
    message: switch (kind) {
      FavouriteKind.anime ||
      FavouriteKind.manga => 'Tap the heart on the page of a title you love.',
      FavouriteKind.character =>
        'Open a character from the page of a title, and tap the heart.',
      FavouriteKind.staff =>
        'Voice actors, directors and authors have a heart on their page too.',
    },
  );
}

/// Offers to put what is only on this device on the profile as well.
class _OnlyHere extends ConsumerStatefulWidget {
  const _OnlyHere(this.count, this.at);

  final int count;
  final String at;

  @override
  ConsumerState<_OnlyHere> createState() => _OnlyHereState();
}

class _OnlyHereState extends ConsumerState<_OnlyHere> {
  var _busy = false;

  Future<void> _share() async {
    final at = widget.at;
    final yes = await confirm(
      context,
      title: 'Add ${widget.count} to $at?',
      message: 'Everybody can see the favourites on your profile there.',
      action: 'Add',
      icon: Icons.favorite_rounded,
    );
    if (!yes || !mounted) return;
    setState(() => _busy = true);
    await ref.read(favouriteSyncProvider).shareAll();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 14),
    child: Card(
      child: ListTile(
        leading: const Icon(Icons.smartphone_rounded),
        title: Text(
          widget.count == 1
              ? '1 is only on this device'
              : '${widget.count} are only on this device',
        ),
        trailing: TextButton(
          onPressed: _busy ? null : _share,
          child: Text('Add to ${widget.at}'),
        ),
      ),
    ),
  );
}

/// The poster of a favourite. Hold it to take it away again.
class FavouriteTile extends ConsumerWidget {
  const FavouriteTile(this.favourite, {super.key, required this.from});

  final SavedFavourite favourite;
  final String from;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = favourite.kind;
    if (!favourite.isPerson) {
      final type = kind == FavouriteKind.anime
          ? MediaType.anime
          : MediaType.manga;
      // With how far they are, when it is on a list.
      final item = (ref.watch(myListProvider(type)).value ?? const [])
          .where((item) => item.media.ids.anilist == favourite.id)
          .firstOrNull;
      if (item != null) return ListItemTile(item, from: from);
    }
    final flight = CoverFlight(
      from: from,
      id: '${kind.name}-${favourite.id}',
      title: favourite.name,
      cover: favourite.cover,
    );
    return TitleTile(
      flight: flight,
      isFavourite: true,
      onLongPress: () => toggleFavourite(
        context,
        ref,
        favourite.key,
        name: favourite.name,
        cover: favourite.cover,
      ),
      onTap: () => context.push(switch (kind) {
        FavouriteKind.anime => Routes.media(MediaType.anime, favourite.id),
        FavouriteKind.manga => Routes.media(MediaType.manga, favourite.id),
        FavouriteKind.character => Routes.personOf(
          PersonKind.character,
          favourite.id,
        ),
        FavouriteKind.staff => Routes.personOf(PersonKind.staff, favourite.id),
      }, extra: flight),
    );
  }
}
