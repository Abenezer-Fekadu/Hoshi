import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show RemoteFile;

import '../../../app/card_style.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/card_carousel.dart';
import '../../../core/widgets/cover_flight.dart';
import '../../../core/widgets/title_tile.dart';

/// What the previews show, for everybody the same. The pictures come from
/// AniList like any other cover, they are not part of Hoshi.
const _media = 'https://s4.anilist.co/file/anilistcdn/media';
final _examples = [
  ('One Piece', '$_media/anime/cover/large/bx21-ELSYx3yMPcKM.jpg'),
  ('One Piece', '$_media/manga/cover/large/bx30013-BeslEMqiPhlk.jpg'),
  (
    'One Piece Film: Red',
    '$_media/anime/cover/large/bx141902-fTyoTk8F8qOl.jpg',
  ),
];
const _banner = '$_media/anime/banner/21-wf37VakJmZqs.jpg';

RemoteFile _file(String url) => RemoteFile(Uri.parse(url));

/// Three posters in the style that is set around them.
class CardPreview extends StatelessWidget {
  const CardPreview({super.key});

  static double _widthIn(BuildContext context) => isWide(context) ? 132 : 104;

  /// Enough for any style.
  static double heightIn(BuildContext context) =>
      _widthIn(context) * CardStyle.of(context).shape.height +
      MediaQuery.textScalerOf(context).scale(TitleTile.labelHeight) +
      // For shadows.
      40;

  @override
  Widget build(BuildContext context) {
    final width = _widthIn(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: Align(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 14,
          children: [
            for (final (index, (title, cover)) in _examples.indexed)
              Flexible(
                child: SizedBox(
                  width: width,
                  height:
                      width * CardStyle.of(context).shape.height +
                      titleTileLabel(context),
                  child: TitleTile(
                    flight: CoverFlight(
                      from: 'preview',
                      id: '$index',
                      title: title,
                      cover: _file(cover),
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

/// A large card in the style that is set around it.
class FeaturePreview extends StatelessWidget {
  const FeaturePreview({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      constraints: const BoxConstraints(maxWidth: 520),
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: FeatureCard(
        title: _examples.first.$1,
        subtitle: 'TV, 1999',
        cover: _file(_examples.first.$2),
        banner: _file(_banner),
        label: '',
        onTap: () {},
        footer: const Row(
          spacing: 6,
          children: [
            Icon(Icons.favorite_rounded, size: 18, color: FeatureCard.text),
            Text(
              '86%',
              style: TextStyle(
                color: FeatureCard.text,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
