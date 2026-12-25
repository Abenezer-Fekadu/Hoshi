import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../app/router.dart';
import '../../core/widgets/motion.dart';

/// Looks like a search field and opens the search page.
class SearchDoor extends StatelessWidget {
  const SearchDoor(this.type, {super.key});

  final MediaType type;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Pressable(
      label: 'Search all ${type.name}',
      onTap: () => context.push(Routes.search()),
      child: Container(
        height: 56,
        padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded, color: colors.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Search all ${type.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 16),
              ),
            ),
            IconButton(
              tooltip: 'Search with filters',
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => context.push(Routes.search(filters: true)),
            ),
          ],
        ),
      ),
    );
  }
}
