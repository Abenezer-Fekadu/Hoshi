import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/favourites.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/expandable_text.dart';
import '../../core/widgets/fact_list.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/title_scaffold.dart';
import '../../core/widgets/title_tile.dart';
import '../favourites/favourite_button.dart';
import '../media/media_tile.dart';
import 'credit_tile.dart';

/// A character, or somebody who makes titles.
class PersonPage extends ConsumerWidget {
  const PersonPage({super.key, required this.personKey, this.flight});

  final PersonKey personKey;
  final CoverFlight? flight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(personProvider(personKey));
    final details = value.value;
    final name = details?.person.name ?? flight?.title ?? '';
    final error = details == null && !value.isLoading ? value.error : null;
    return TitleScaffold(
      title: name,
      cover: details?.person.picture ?? flight?.cover,
      flight: flight,
      replacement: error == null
          ? null
          : MessageView.error(
              error,
              onRetry: () => ref.invalidate(personProvider(personKey)),
            ),
      actions: [
        if (name.isNotEmpty)
          FavouriteButton(
            favouritePerson(personKey.kind, personKey.id),
            name: name,
            cover: details?.person.picture ?? flight?.cover,
          ),
        if (details?.webUrl case final url?)
          FloatingIconButton(
            icon: Icons.open_in_new_rounded,
            label: 'Open in browser',
            onTap: () => launchUrl(url, mode: LaunchMode.externalApplication),
          ),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: TitleHeader(
            title: name,
            isLoading: details == null,
            facts: [details?.nativeName],
            children: [
              if (details?.favourites case final count? when count > 0) ...[
                const SizedBox(height: 14),
                _Loved(count),
              ],
              if (details?.description case final text?) ...[
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Entrance(index: 1, child: ExpandableText(text)),
                ),
              ],
            ],
          ),
        ),
        if (details != null) _Details(details),
      ],
    );
  }
}

class _Loved extends StatelessWidget {
  const _Loved(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      Icon(
        Icons.favorite_rounded,
        size: 18,
        color: Theme.of(context).colorScheme.primary,
      ),
      Flexible(
        child: Text(
          'A favourite of ${formatCount(count)}',
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ),
    ],
  );
}

class _Details extends StatelessWidget {
  const _Details(this.details);

  final PersonDetails details;

  @override
  Widget build(BuildContext context) {
    final isCharacter = details.person.kind == PersonKind.character;
    return SliverList.list(
      children: [
        const SizedBox(height: 22),
        FactList({
          ...details.facts,
          'Also called': details.otherNames.join('\n'),
        }),
        if (details.voices.isNotEmpty) ...[
          const SectionTitle('Voiced by'),
          CreditShelf(details.voices, from: 'voices'),
        ],
        if (details.roles.isNotEmpty) ...[
          const SectionTitle('Gives a voice to'),
          CreditShelf(details.roles, from: 'roles'),
        ],
        if (details.titles.isNotEmpty) ...[
          SectionTitle(isCharacter ? 'Appears in' : 'Worked on'),
          TitleShelf(
            count: details.titles.length,
            itemBuilder: (index) {
              final RelatedMedia(:relation, :media) = details.titles[index];
              return MediaTile(media, from: 'appearances', caption: relation);
            },
          ),
        ],
      ],
    );
  }
}
