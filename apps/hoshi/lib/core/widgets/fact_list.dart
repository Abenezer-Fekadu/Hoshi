import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// Names with a value each, on a card. Null values are left out.
class FactList extends StatelessWidget {
  const FactList(this.facts, {super.key});

  final Map<String, String?> facts;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final known = [
      for (final MapEntry(:key, :value) in facts.entries)
        if (value != null && value.isNotEmpty) (key, value),
    ];
    if (known.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Column(
            children: [
              for (final (name, value) in known)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 118,
                        child: Text(
                          name,
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          value,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
