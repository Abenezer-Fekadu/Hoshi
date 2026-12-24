import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/remote_image.dart';

/// Somebody's portrait with their name and part. Opens their page.
class CreditTile extends StatelessWidget {
  const CreditTile(this.credit, {super.key, required this.from, this.note});

  static const double _width = 108;

  /// A gap, two lines for the name and one for the part.
  static double heightFor(BuildContext context, double width) =>
      width * 1.5 + 10 + MediaQuery.textScalerOf(context).scale(58);

  final Credit credit;

  /// See [CoverFlight.from].
  final String from;

  /// Shown in place of the part.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final person = credit.person;
    final role = note ?? credit.role;
    final flight = CoverFlight(
      from: from,
      id: '${person.kind.name}-${person.id}',
      title: person.name,
      cover: person.picture,
    );
    return Pressable(
      label: '${person.name}, $role',
      radius: 20,
      onTap: () => context.push(Routes.person(person), extra: flight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CoverImage(
            cover: person.picture,
            title: person.name,
            heroTag: flight.tag,
          ),
          const SizedBox(height: 10),
          Text(
            person.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(height: 1.25),
          ),
          Text(
            role,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// One row of people that scrolls sideways.
class CreditShelf extends StatelessWidget {
  const CreditShelf(this.credits, {super.key, required this.from});

  final List<Credit> credits;
  final String from;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: CreditTile.heightFor(context, CreditTile._width),
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      clipBehavior: Clip.none,
      itemCount: credits.length,
      separatorBuilder: (_, _) => const SizedBox(width: 14),
      itemBuilder: (context, index) => SizedBox(
        width: CreditTile._width,
        child: Entrance(
          index: index,
          child: CreditTile(credits[index], from: from),
        ),
      ),
    ),
  );
}
