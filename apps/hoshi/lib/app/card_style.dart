import 'package:material_ui/material_ui.dart';

/// Where a poster has its title.
enum PosterStyle {
  below('Below', 'The title stands under the cover'),
  over('On the cover', 'Larger covers with the title at their foot'),
  bare('Cover only', 'Nothing but covers, as close as they can be');

  const PosterStyle(this.label, this.description);

  final String label;
  final String description;
}

/// How round everything with corners is.
enum Corners {
  sharp('Sharp', .25),
  soft('Soft', .6),
  round('Round', 1);

  const Corners(this.label, this.share);

  final String label;

  /// Of the roundness the app was drawn with.
  final double share;
}

/// What cards are made of.
enum CardSurface {
  filled('Filled'),
  outlined('Outlined'),
  raised('Raised');

  const CardSurface(this.label);

  final String label;
}

/// How cards look and which effects are on. It comes with the theme, so that
/// every widget can ask for it.
@immutable
class CardStyle extends ThemeExtension<CardStyle> {
  const CardStyle({
    this.poster = PosterStyle.below,
    this.corners = Corners.round,
    this.surface = CardSurface.filled,
    this.badges = true,
    this.hearts = true,
    this.glow = true,
    this.entrances = true,
    this.flights = true,
    this.drift = true,
  });

  final PosterStyle poster;
  final Corners corners;
  final CardSurface surface;

  /// The words on a poster, such as "4 / 12".
  final bool badges;

  /// The mark on favourites.
  final bool hearts;

  /// Colours of a cover behind the page. A blur over half the screen.
  final bool glow;

  /// Posters and rows that arrive one after the other.
  final bool entrances;

  /// Covers that fly to the page of their title.
  final bool flights;

  /// Pictures that move slower than the card they are in.
  final bool drift;

  static CardStyle of(BuildContext context) =>
      Theme.of(context).extension<CardStyle>() ?? const CardStyle();

  @override
  CardStyle copyWith({
    PosterStyle? poster,
    Corners? corners,
    CardSurface? surface,
  }) => CardStyle(
    poster: poster ?? this.poster,
    corners: corners ?? this.corners,
    surface: surface ?? this.surface,
    badges: badges,
    hearts: hearts,
    glow: glow,
    entrances: entrances,
    flights: flights,
    drift: drift,
  );

  /// There is nothing between two of these.
  @override
  CardStyle lerp(CardStyle? other, double t) =>
      t < .5 || other == null ? this : other;

  @override
  bool operator ==(Object other) =>
      other is CardStyle &&
      other.poster == poster &&
      other.corners == corners &&
      other.surface == surface &&
      other.badges == badges &&
      other.hearts == hearts &&
      other.glow == glow &&
      other.entrances == entrances &&
      other.flights == flights &&
      other.drift == drift;

  @override
  int get hashCode => Object.hash(
    poster,
    corners,
    surface,
    badges,
    hearts,
    glow,
    entrances,
    flights,
    drift,
  );
}

extension CornersOfContext on BuildContext {
  /// Corners that were drawn with [radius], as round as the person wants them.
  BorderRadius corner(double radius) =>
      BorderRadius.circular(radius * CardStyle.of(this).corners.share);
}
