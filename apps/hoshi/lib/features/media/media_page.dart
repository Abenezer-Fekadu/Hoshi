import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/category_repository.dart';
import '../../core/format.dart';
import '../../core/library_repository.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/my_list.dart';
import '../../core/tracking/source_match.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/expandable_text.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/title_scaffold.dart';
import '../../core/widgets/title_tile.dart';
import '../categories/category_sheet.dart';
import '../details/details_page.dart' show unitIcon;
import '../details/next_unit.dart';
import '../details/unit_list.dart';
import 'list_editor.dart';
import 'media_tile.dart';
import 'quick_track.dart';
import 'source_bar.dart';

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
  String? _sourceId;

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

    final sourceId =
        _sourceId ?? ref.watch(chosenSourceProvider(_key)).value?.id;
    // The unit tab may not be open, but the large button needs this too.
    final match = sourceId == null
        ? const AsyncData<TitleKey?>(null)
        : ref.watch(sourceTitleProvider((media: _key, sourceId: sourceId)));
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
        if (entry != null) CategoryButton(catalogueMember(_key.id)),
        if (details?.webUrl != null)
          FloatingIconButton(
            icon: Icons.open_in_new_rounded,
            label: 'Open in browser',
            onTap: () => launchUrl(
              details!.webUrl!,
              mode: LaunchMode.externalApplication,
            ),
          ),
      ],
      slivers: [
        SliverToBoxAdapter(child: _header(context, title, details, tab, entry)),
        if (details == null)
          const UnitListSkeleton()
        else if (tab == _Tab.about)
          _About(details)
        else ...[
          SliverToBoxAdapter(
            child: SourceBar(
              details.media,
              sourceId: sourceId,
              match: match,
              onSourceChosen: (id) => setState(() => _sourceId = id),
            ),
          ),
          if (titleKey != null)
            _SourceUnits(titleKey, tracked: entry?.progress ?? 0)
          else if (match.isLoading)
            const UnitListSkeleton(),
        ],
      ],
      bar: media == null ? null : _bar(context, media, title, entry, titleKey),
    );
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
      children: [
        if (next != null) ...[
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
        const SizedBox(height: 22),
        Align(
          alignment: wide ? Alignment.centerLeft : Alignment.center,
          child: PillSwitch(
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
            units,
            ref.watch(progressProvider(titleKey!)).value ?? const {},
            tracked: entry?.progress ?? 0,
          );
    final manga = media.type == MediaType.manga;
    return TitleBar(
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
  const _SourceUnits(this.titleKey, {required this.tracked});

  final TitleKey titleKey;
  final int tracked;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(
    detailsProvider(titleKey),
  )) {
    AsyncValue(:final value?) => UnitList(titleKey, value, tracked: tracked),
    AsyncValue(:final error?, isLoading: false) => SliverToBoxAdapter(
      child: MessageView.error(
        error,
        onRetry: () => ref
          ..invalidate(sourceProvider(titleKey.sourceId))
          ..invalidate(detailsProvider(titleKey)),
      ),
    ),
    _ => const UnitListSkeleton(),
  };
}

class _About extends StatelessWidget {
  const _About(this.details);

  final CatalogDetails details;

  @override
  Widget build(BuildContext context) {
    final media = details.media;
    final others = media.titles.all;
    final facts = {
      'Status': media.status?.label,
      'Studio': details.studio,
      'Length': switch (details.minutesPerEpisode) {
        null => null,
        1 => '1 minute',
        final minutes => '$minutes minutes',
      },
      'Also known as': others.length < 2 ? null : others.skip(1).join('\n'),
    };
    return SliverList.list(
      children: [
        const SizedBox(height: 22),
        if (details.description != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: gutter),
            child: Entrance(child: ExpandableText(details.description!)),
          ),
        const SizedBox(height: 14),
        for (final MapEntry(:key, :value) in facts.entries)
          if (value != null) _fact(context, key, value),
        if (details.links.isNotEmpty) ...[
          const SectionTitle('Official links'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: gutter),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (:name, :url) in details.links)
                  ActionChip(
                    avatar: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text(name),
                    tooltip: url.host,
                    onPressed: () =>
                        launchUrl(url, mode: LaunchMode.externalApplication),
                  ),
              ],
            ),
          ),
        ],
        if (details.related.isNotEmpty) ...[
          const SectionTitle('Related'),
          TitleShelf(
            count: details.related.length,
            itemBuilder: (index) {
              final RelatedMedia(:relation, :media) = details.related[index];
              return MediaTile(media, from: 'related', caption: relation);
            },
          ),
        ],
        if (details.recommended.isNotEmpty) ...[
          const SectionTitle('You might also like'),
          TitleShelf(
            count: details.recommended.length,
            itemBuilder: (index) =>
                MediaTile(details.recommended[index], from: 'recommended'),
          ),
        ],
      ],
    );
  }

  Widget _fact(BuildContext context, String name, String value) => Padding(
    padding: const EdgeInsets.fromLTRB(gutter, 6, gutter, 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            name,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}
