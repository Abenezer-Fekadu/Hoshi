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
      PillRow(
        Settings.posterSize,
        'Size',
        {for (final size in PosterSize.values) size: size.label},
        icon: Icons.photo_size_select_large_rounded,
        width: 80,
      ),
      PillRow(
        Settings.posterShape,
        'Shape',
        {for (final shape in PosterShape.values) shape: shape.label},
        icon: Icons.crop_portrait_rounded,
        width: 80,
      ),
      PillRow(
        Settings.posterOutline,
        'Outline',
        {for (final outline in PosterOutline.values) outline: outline.label},
        icon: Icons.border_style_rounded,
        width: 80,
      ),
      PillRow(
        Settings.posterShadow,
        'Shadow',
        {for (final shadow in PosterShadow.values) shadow: shadow.label},
        icon: Icons.filter_none_rounded,
        width: 80,
      ),
      if (ref.setting(Settings.posterStyle).canAlign)
        PillRow(Settings.posterTitle, 'Title', {
          for (final title in PosterTitle.values) title: title.label,
        }, icon: Icons.format_align_center_rounded),
    ]),
    SettingsSection('On the posters', [
      const ToggleRow(
        Settings.posterBadges,
        'How far you are',
        icon: Icons.donut_large_rounded,
        subtitle: 'In numbers, with how much is out',
      ),
      const ToggleRow(
        Settings.posterBars,
        'A progress bar',
        icon: Icons.linear_scale_rounded,
      ),
      const ToggleRow(
        Settings.posterHearts,
        'A heart on favourites',
        icon: Icons.favorite_rounded,
      ),
      if (ref.setting(Settings.posterBadges) ||
          ref.setting(Settings.posterHearts)) ...[
        PillRow(Settings.badgeLook, 'Their look', {
          for (final look in BadgeLook.values) look: look.label,
        }, icon: Icons.label_rounded),
        PillRow(Settings.badgePlace, 'Their place', {
          for (final place in BadgePlace.values) place: place.label,
        }, icon: Icons.picture_in_picture_rounded),
      ],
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
