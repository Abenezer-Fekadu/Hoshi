import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/card_style.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/widgets/card_carousel.dart';
import '../../../core/widgets/page_header.dart';
import '../settings_widgets.dart';
import '../style_picker.dart';
import 'card_preview.dart';

/// What posters, large cards and panels look like.
class CardSettings extends ConsumerWidget {
  const CardSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingsPart([
    const SectionTitle('Posters'),
    const PosterStylePicker(),
    SettingsSection(null, [
      PillRow(Settings.posterSize, 'Size', {
        for (final size in PosterSize.values) size: size.label,
      }, icon: Icons.photo_size_select_large_rounded),
      const ToggleRow(
        Settings.posterBadges,
        'Progress',
        icon: Icons.donut_large_rounded,
        subtitle: 'How far you are, and how much is out',
      ),
      const ToggleRow(
        Settings.posterHearts,
        'A heart on favourites',
        icon: Icons.favorite_rounded,
      ),
      const ToggleRow(
        Settings.showCountUp,
        'A button for the next one',
        icon: Icons.plus_one_rounded,
        subtitle: 'Marks it as watched or read',
      ),
    ]),
    const SectionTitle('Large cards'),
    StylePicker(
      options: FeatureStyle.values,
      value: ref.setting(Settings.featureStyle),
      label: (style) => style.label,
      description: (style) => style.description,
      height: CardCarousel.height,
      style: (now, feature) => now.copyWith(feature: feature),
      preview: (_) => const FeaturePreview(),
      onChanged: (style) => ref.change(Settings.featureStyle, style),
    ),
    SettingsSection('Shape', [
      PillRow(Settings.corners, 'Corners', {
        for (final corners in Corners.values) corners: corners.label,
      }, icon: Icons.rounded_corner_rounded),
      PillRow(Settings.surface, 'Panels', {
        for (final surface in CardSurface.values) surface: surface.label,
      }, icon: Icons.layers_rounded),
    ]),
  ]);
}

/// What posters look like. Also in the sheet that arranges Home.
class PosterStylePicker extends ConsumerWidget {
  const PosterStylePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => StylePicker(
    options: PosterStyle.values,
    value: ref.setting(Settings.posterStyle),
    label: (style) => style.label,
    description: (style) => style.description,
    height: CardPreview.heightIn(context),
    style: (now, poster) => now.copyWith(poster: poster),
    preview: (_) => const CardPreview(),
    onChanged: (style) => ref.change(Settings.posterStyle, style),
  );
}
