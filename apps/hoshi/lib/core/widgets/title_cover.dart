import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show RemoteFile;

import '../../app/card_style.dart';
import '../../app/theme.dart';
import '../tracking/title_pictures.dart';
import 'motion.dart';
import 'remote_image.dart';

/// The cover that a site gave for a title or, where that is missing or cannot
/// be loaded, the one of the catalogue.
class TitleCover extends StatelessWidget {
  const TitleCover({
    super.key,
    required this.of,
    required this.cover,
    this.radius = 20,
    this.heroTag,
  });

  final PicturedTitle of;
  final RemoteFile? cover;
  final double radius;
  final String? heroTag;

  @override
  Widget build(BuildContext context) => CoverImage(
    cover: cover,
    title: of.name,
    radius: radius,
    heroTag: heroTag,
    otherwise: (nothing) => _FromCatalogue(of, nothing),
  );
}

class _FromCatalogue extends ConsumerWidget {
  const _FromCatalogue(this.of, this.nothing);

  final PicturedTitle of;
  final Widget nothing;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(titlePicturesProvider(of)).value?.cover) {
        null => nothing,
        final cover => CoverImage(cover: cover, title: of.name, radius: 0),
      };
}

/// A title as a card: its wide picture behind everything, its cover standing
/// in front. Dark in every theme, so that white text can be read on it.
class PictureCard extends ConsumerWidget {
  const PictureCard({
    super.key,
    required this.of,
    required this.cover,
    required this.onTap,
    required this.label,
    required this.children,
    this.banner,
    this.onLongPress,
    this.heroTag,
    this.isNew = false,
  });

  static const height = 124.0;

  final PicturedTitle of;
  final RemoteFile? cover;

  /// The wide picture, if it is known already.
  final RemoteFile? banner;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Read aloud in place of the contents.
  final String label;
  final String? heroTag;

  /// Puts a line in the accent colour around it.
  final bool isNew;

  /// From top to bottom, next to the cover.
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = banner == null
        ? ref.watch(titlePicturesProvider(of)).value
        : null;
    final wide = banner ?? found?.banner;
    final behind = found?.cover ?? cover;
    final corner = context.corner(cornerRadius);
    return Pressable(
      label: label,
      onTap: onTap,
      onLongPress: onLongPress,
      radius: cornerRadius,
      child: Container(
        height: PictureCard.height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF14171E),
          borderRadius: corner,
        ),
        foregroundDecoration: isNew
            ? BoxDecoration(
                borderRadius: corner,
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 2,
                ),
              )
            : null,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (wide == null)
              CoverWash(cover: behind, opacity: .8)
            else
              Image(
                image: remoteImageProvider(wide),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    CoverWash(cover: behind, opacity: .8),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xE60B0D12),
                    Color(0xB30B0D12),
                    Color(0x400B0D12),
                  ],
                  stops: [0, .55, 1],
                ),
              ),
            ),
            Row(
              children: [
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: TitleCover(
                    of: of,
                    cover: cover,
                    radius: 16,
                    heroTag: heroTag,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 14, 18, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: children,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A word in a [PictureCard], such as when something came out.
class PictureTag extends StatelessWidget {
  const PictureTag(this.text, {super.key, this.highlighted = false});

  final String text;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: highlighted
            ? theme.colorScheme.primary
            : Colors.white.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: theme.textTheme.labelMedium?.copyWith(
          color: highlighted ? theme.colorScheme.onPrimary : Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
