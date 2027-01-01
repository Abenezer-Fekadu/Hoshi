import 'package:material_ui/material_ui.dart';

/// Where a poster has its title.
enum PosterStyle {
  below('Below', 'The title stands under the cover'),
  over('On the cover', 'Larger covers with the title at their foot'),
  bare('Cover only', 'Nothing but covers, as close as they can be'),
  framed('Framed', 'Cover and title together on a small card'),
  glass('Glass', 'The title on a pane that floats on the cover'),
  photo('Photo', 'Instant photos, pinned up a little crooked'),
  ticket('Ticket', 'A cinema ticket with the title on its stub'),
  spine('Spine', 'Books, with the title along the back'),
  ink('Ink', 'A drawn outline and a coloured shadow'),
  manga('Manga', 'A black and white panel, cut at a slant');

  const PosterStyle(this.label, this.description);

  final String label;
  final String description;

  /// Whether the title stands under the cover.
  bool get hasLabel => switch (this) {
    below || framed || photo || ticket || ink || manga => true,
    over || bare || glass || spine => false,
  };

  /// Whether the title can be on the left or in the middle.
  bool get canAlign => switch (this) {
    bare || photo || spine => false,
    _ => true,
  };
}

/// How high a cover is.
enum PosterShape {
  tall('Tall', 1.5),
  short('Short', 1.25),
  square('Square', 1);

  const PosterShape(this.label, this.height);

  final String label;

  /// For its width.
  final double height;
}

/// What is drawn around a cover.
enum PosterOutline {
  none('None'),
  thin('Thin'),
  accent('Accent');

  const PosterOutline(this.label);

  final String label;
}

/// What a cover throws on the page.
enum PosterShadow {
  none('None'),
  soft('Soft'),
  accent('Accent');

  const PosterShadow(this.label);

  final String label;
}

/// What is behind the words on a cover.
enum BadgeLook {
  pill('Pill'),
  plain('Plain');

  const BadgeLook(this.label);

  final String label;
}

/// How a title is aligned with its cover.
enum PosterTitle {
  left('Left', TextAlign.start),
  centre('Centre', TextAlign.center);

  const PosterTitle(this.label, this.align);

  final String label;
  final TextAlign align;
}

/// The corner of a cover that has the words on it.
enum BadgePlace {
  bottom('Bottom'),
  top('Top');

  const BadgePlace(this.label);

  final String label;
}

/// What the large cards on Home and Discover look like.
enum FeatureStyle {
  beside('Side by side', 'The words on the left, the cover on the right'),
  scene('Scene', 'One large picture with the words at its foot'),
  glass('Glass', 'The words on a pane of frosted glass'),
  ink('Ink', 'Black and white, like a page of manga');

  const FeatureStyle(this.label, this.description);

  final String label;
  final String description;
}

/// How long everything takes that moves.
enum Pace {
  calm('Calm', 1.6),
  normal('Normal', 1),
  swift('Swift', .55);

  const Pace(this.label, this.factor);

  final String label;
  final double factor;
}

/// How large the bar at the bottom is.
enum DockSize {
  small('Small', .85),
  normal('Normal', 1),
  large('Large', 1.18);

  const DockSize(this.label, this.scale);

  final String label;
  final double scale;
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
    this.shape = PosterShape.tall,
    this.outline = PosterOutline.none,
    this.shadow = PosterShadow.none,
    this.badgeLook = BadgeLook.pill,
    this.titles = PosterTitle.left,
    this.badgePlace = BadgePlace.bottom,
    this.bars = true,
    this.feature = FeatureStyle.beside,
    this.solid = 1,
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
  final PosterShape shape;
  final PosterOutline outline;
  final PosterShadow shadow;
  final BadgeLook badgeLook;
  final PosterTitle titles;
  final BadgePlace badgePlace;

  /// The line on a poster that fills as somebody goes on.
  final bool bars;
  final FeatureStyle feature;

  /// Of what floats over a page. Below 1 it is glass.
  final double solid;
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
    FeatureStyle? feature,
    Corners? corners,
    CardSurface? surface,
  }) => CardStyle(
    poster: poster ?? this.poster,
    shape: shape,
    outline: outline,
    shadow: shadow,
    badgeLook: badgeLook,
    titles: titles,
    badgePlace: badgePlace,
    bars: bars,
    feature: feature ?? this.feature,
    solid: solid,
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
      other.shape == shape &&
      other.outline == outline &&
      other.shadow == shadow &&
      other.badgeLook == badgeLook &&
      other.titles == titles &&
      other.badgePlace == badgePlace &&
      other.bars == bars &&
      other.feature == feature &&
      other.solid == solid &&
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
    shape,
    outline,
    shadow,
    badgeLook,
    titles,
    badgePlace,
    bars,
    feature,
    solid,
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
