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
    this.onArrange,
  });

  final List<({HomeSection section, int count})> tabs;
  final MediaType type;
  final HomeSection open;
  final ValueChanged<HomeSection> onChanged;

  /// Adds a button behind the last one.
  final VoidCallback? onArrange;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(gutter, 12, gutter, 12),
    child: Row(
      spacing: 8,
      children: [
        for (final (:section, :count) in tabs)
          ChoiceChip(
            label: Text('${section.label(type)} $count'),
            showCheckmark: false,
            selected: section == open,
            onSelected: (_) => onChanged(section),
          ),
        if (onArrange != null)
          IconButton.filledTonal(
            tooltip: 'Arrange Home',
            icon: const Icon(Icons.dashboard_customize_rounded, size: 18),
            onPressed: onArrange,
          ),
      ],
    ),
  );
}
