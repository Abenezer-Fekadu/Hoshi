import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/library_repository.dart';
import '../../core/net/offline.dart';
import '../../core/preferences/preferences.dart';
import '../../core/share.dart';
import '../../core/sources/episode_facts.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/favourites.dart';
import '../../core/tracking/my_list.dart';
import '../../core/tracking/source_match.dart';
import '../../core/tracking/tracked.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/title_scaffold.dart';
import '../details/details_page.dart' show unitIcon;
import '../details/next_unit.dart';
import '../details/unit_list.dart';
import '../favourites/favourite_button.dart';
import '../lists/list_picker.dart';
import '../notes/title_shelf.dart';
import '../web/web_page.dart';
import 'about_title.dart';
import 'list_editor.dart';
import 'quick_track.dart';
import 'source_bar.dart';
import 'title_extras.dart';

enum _Tab { units, about }

/// A title as the catalogue has it, with its episodes or chapters from an
/// extension.
class CatalogTitlePage extends ConsumerStatefulWidget {
  const CatalogTitlePage({super.key, required this.mediaKey, this.flight});

  final CatalogKey mediaKey;
  final CoverFlight? flight;

  @override
  ConsumerState<CatalogTitlePage> createState() => _CatalogTitlePageState();
}

class _CatalogTitlePageState extends ConsumerState<CatalogTitlePage> {
  /// Null until the person chooses.
  _Tab? _tab;
  final _tabs = GlobalKey();
  String? _sourceId;

  /// The extension that failed, when the person wants to look further.
  String? _past;

  /// The first one that did not have the title.
  String? _without;

  CatalogKey get _key => widget.mediaKey;

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(catalogDetailsProvider(_key.id));
    final details = value.value;
    final media = details?.media;
    final entry = ref.watch(listEntryProvider(_key));
    final title = media == null
        ? widget.flight?.title ?? ''
        : ref.watch(titleOfProvider)(media);
    final error = details == null && !value.isLoading ? value.error : null;
    // Somebody who follows a title comes to continue, anybody else to find
    // out what it is.
    final tab = _tab ?? (entry == null ? _Tab.about : _Tab.units);

    var sourceId = _sourceId ?? ref.watch(chosenSourceProvider(_key)).value?.id;
    // The unit tab may not be open, but the large button needs this too.
    var match = sourceId == null
        ? const AsyncData<TitleKey?>(null)
        : ref.watch(sourceTitleProvider((media: _key, sourceId: sourceId)));
    var looking = false;
    if (sourceId != null && _looksFurther(sourceId, match)) {
      _without ??= sourceId;
      final other = ref.watch(
        otherSourceProvider((media: _key, sourceId: sourceId)),
      );
      looking = other.isLoading;
      if (other.value case final found?) {
        sourceId = found.id;
        match = ref.watch(
          sourceTitleProvider((media: _key, sourceId: found.id)),
        );
      }
    }
    final titleKey = match.value;

    return TitleScaffold(
      title: title,
      cover: media?.cover ?? widget.flight?.cover,
      banner: media?.banner,
      flight: widget.flight,
      replacement: error == null
          ? null
          : MessageView.error(
              error,
              onRetry: () => ref.invalidate(catalogDetailsProvider(_key.id)),
            ),
      actions: [
        if (media != null)
          FavouriteButton(
            favouriteMedia(media.type, media.ids.anilist),
            name: title,
            cover: media.cover,
          ),
        if (details?.webUrl case final url?)
          FloatingIconButton(
            icon: Icons.share_rounded,
            label: 'Share',
            onTap: () async {
              if (!await shareText('$title\n$url') && context.mounted) {
                showMessage(context, 'Link copied');
              }
            },
          ),
        if (details?.webUrl != null)
          FloatingIconButton(
            icon: Icons.language_rounded,
            label: 'Open its web page',
            onTap: () => openWebPage(context, details!.webUrl!, title: title),
          ),
      ],
      slivers: [
        SliverToBoxAdapter(child: _header(context, title, details, tab, entry)),
        if (details == null)
          const UnitListSkeleton()
        else if (tab == _Tab.about)
          AboutTitle(details)
        else ...[
          SliverToBoxAdapter(
            child: SourceBar(
              details.media,
              sourceId: sourceId,
              match: match,
              looking: looking,
              insteadOf: _sourceId == null && _without != sourceId
                  ? _without
                  : null,
              onSourceChosen: (id) => setState(() => _sourceId = id),
            ),
          ),
          if (looking)
            const UnitListSkeleton()
          else if (titleKey != null)
            _SourceUnits(
              titleKey,
              tracked: trackedBy(entry),
              next: details.media.next,
              onLookFurther: _past == sourceId
                  ? null
                  : () => setState(() {
                      _past = sourceId;
                      _sourceId = null;
                    }),
            )
          else if (match.isLoading)
            const UnitListSkeleton(),
        ],
      ],
      bar: media == null ? null : _bar(context, media, title, entry, titleKey),
    );
  }

  /// Whether to ask the other extensions as well. One that has the title but
  /// does not answer may only be down for a moment, so that is up to the
  /// person.
  bool _looksFurther(String sourceId, AsyncValue<TitleKey?> match) {
    if (_sourceId != null || ref.watch(offlineProvider).isOn) return false;
    if (_past == sourceId) return true;
    if (!ref.setting(Settings.tryOtherSources) || match.isLoading) return false;
    final title = match.value;
    return title == null ||
        (ref.watch(detailsProvider(title)).value?.units.isEmpty ?? false);
  }

  Widget _header(
    BuildContext context,
    String title,
    CatalogDetails? details,
    _Tab tab,
    ListEntry? entry,
  ) {
    final media = details?.media;
    final manga = _key.type == MediaType.manga;
    final count = media?.unitCount;
    final next = media?.next;
    final wide = isWide(context);
    return TitleHeader(
      title: title,
      isLoading: details == null,
      facts: [
        media?.format,
        if (media?.year != null) '${media!.year}',
        if (count != null)
          '$count ${manga ? 'chapter' : 'episode'}${count == 1 ? '' : 's'}',
        if (media?.score != null) '${media!.score}% liked it',
      ],
      genres: media?.genres.take(4).toList() ?? const [],
      onGenre: media == null
          ? null
          : (genre) {
              // Search looks for what the switch at the top says.
              ref.change(Settings.mediaType, media.type).ignore();
              context.push(Routes.search(genre: genre));
            },
      children: [
        if (next != null && tab == _Tab.about) ...[
          const SizedBox(height: 14),
          Text(
            'Episode ${next.number} ${formatUntil(next.airsAt)}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        if (media != null && entry != null) ...[
          const SizedBox(height: 20),
          TrackCard(ListItem(media, entry), title: title),
        ],
        if (media != null)
          switch (keptMedia(media, title)) {
            (final key, final entry) => TitleShelf(key, entry),
          },
        if (details != null && SeasonButtons.of(details).isNotEmpty) ...[
          const SizedBox(height: 20),
          SeasonButtons(details),
        ],
        const SizedBox(height: 22),
        Align(
          alignment: wide ? Alignment.centerLeft : Alignment.center,
          child: PillSwitch(
            key: _tabs,
            options: {
              _Tab.units: manga ? 'Chapters' : 'Episodes',
              _Tab.about: 'About',
            },
            optionWidth: 104,
            value: tab,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
        ),
      ],
    );
  }

  Widget _bar(
    BuildContext context,
    CatalogMedia media,
    String title,
    ListEntry? entry,
    TitleKey? titleKey,
  ) {
    final units = titleKey == null
        ? null
        : ref.watch(detailsProvider(titleKey)).value?.units;
    final next = units == null
        ? null
        : nextUnit(
            media.type,
            ref.pickUnits(titleKey!, units),
            ref.watch(progressProvider(titleKey)).value ?? const {},
            tracked: trackedBy(entry),
          );
    final manga = media.type == MediaType.manga;
    return TitleBar(
      onInfo: () => setState(() => _tab = _Tab.about),
      infoKey: _tabs,
      icon: unitIcon(media.type),
      label: next?.label ?? (manga ? 'See chapters' : 'See episodes'),
      onPressed: () => next == null
          ? setState(() => _tab = _Tab.units)
          : context.push(Routes.unit(titleKey!, next.unit.id)),
      secondary: TitleBarButton(
        icon: statusIcon(entry?.status),
        label: entry == null
            ? 'Add to my list'
            : 'On my list: ${entry.status.label(media.type)}',
        selected: entry != null,
        onTap: () => editListEntry(context, ref, media, title),
      ),
    );
  }
}

class _SourceUnits extends ConsumerWidget {
  const _SourceUnits(
    this.titleKey, {
    required this.tracked,
    this.next,
    this.onLookFurther,
  });

  final TitleKey titleKey;
  final Tracked tracked;
  final NextEpisode? next;

  /// Asks the other extensions.
  final VoidCallback? onLookFurther;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(detailsProvider(titleKey))) {
        AsyncValue(:final value?) => UnitList(
          titleKey,
          value,
          tracked: tracked,
          next: next,
        ),
        AsyncValue(:final error?, isLoading: false) => SliverToBoxAdapter(
          child: Column(
            children: [
              MessageView.error(
                error,
                onRetry: () => ref
                  ..invalidate(sourceProvider(titleKey.sourceId))
                  ..invalidate(detailsProvider(titleKey)),
              ),
              if (onLookFurther != null &&
                  !ref.watch(offlineProvider).isOn &&
                  (ref.watch(sourcesForProvider(titleKey.type)).value?.length ??
                          0) >
                      1)
                TextButton(
                  onPressed: onLookFurther,
                  child: const Text('Look at other extensions'),
                ),
            ],
          ),
        ),
        _ => const UnitListSkeleton(),
      };
}
