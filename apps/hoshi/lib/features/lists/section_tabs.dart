import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../app/theme.dart';
import '../../core/home_sections.dart';

/// The person's lists by name, in a row that scrolls sideways.
class SectionTabs extends StatelessWidget {
  const SectionTabs(
    this.tabs, {
    super.key,
    required this.type,
    required this.open,
    required this.onChanged,
    this.counts = true,
  });

  final List<({HomeSection section, int count})> tabs;
  final MediaType type;
  final HomeSection open;
  final ValueChanged<HomeSection> onChanged;

  /// Whether to say how many titles each has.
  final bool counts;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(gutter, 12, gutter, 12),
    child: Row(
      spacing: 8,
      children: [
        for (final (:section, :count) in tabs)
          ChoiceChip(
            label: Text(
              counts ? '${section.label(type)} $count' : section.label(type),
            ),
            showCheckmark: false,
            selected: section == open,
            onSelected: (_) => onChanged(section),
          ),
      ],
    ),
  );
}
