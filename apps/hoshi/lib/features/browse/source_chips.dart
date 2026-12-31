import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/sources/extension_service.dart';
import '../../core/widgets/motion.dart';
import '../extensions/extension_widgets.dart';

/// Where to look: in all [sources] at once, or in one of them.
class SourceChips extends StatefulWidget {
  const SourceChips(
    this.sources, {
    super.key,
    required this.all,
    required this.selected,
    required this.onSelected,
    required this.onMore,
  });

  final List<InstalledExtension> sources;

  /// What to call all of them.
  final String all;

  /// Null is for all of them.
  final String? selected;
  final ValueChanged<String?> onSelected;

  /// Opens the whole list, when there are too many to show.
  final VoidCallback onMore;

  @override
  State<SourceChips> createState() => _SourceChipsState();
}

class _SourceChipsState extends State<SourceChips> {
  static const _most = 12;

  final _chosen = GlobalKey();

  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(SourceChips old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _show();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_chosen.currentContext case final chip?) {
      Scrollable.ensureVisible(
        chip,
        alignment: .5,
        duration: Motion.of(chip, Motion.standard),
        curve: Motion.settle,
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final SourceChips(:sources, :selected, :onSelected, :onMore) = widget;
    final shown = sources.take(_most).toList();
    // One from further down comes first, to be seen at all.
    if (sources.where((s) => s.id == selected).firstOrNull case final one?
        when !shown.contains(one)) {
      shown.insert(0, one);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(gutter, 10, gutter, 0),
      child: Row(
        spacing: 8,
        children: [
          ChoiceChip(
            key: selected == null ? _chosen : null,
            label: Text(widget.all),
            showCheckmark: false,
            selected: selected == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final source in shown)
            ChoiceChip(
              key: selected == source.id ? _chosen : null,
              avatar: ExtensionBadge(source.manifest, size: 24, marked: false),
              label: Text(source.manifest.name),
              showCheckmark: false,
              selected: selected == source.id,
              onSelected: (_) => onSelected(source.id),
            ),
          if (sources.length > shown.length)
            ActionChip(
              avatar: const Icon(Icons.search_rounded, size: 18),
              label: Text('${sources.length - shown.length} more'),
              onPressed: onMore,
            ),
        ],
      ),
    );
  }
}
