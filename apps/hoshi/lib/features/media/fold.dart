import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/haptics.dart';
import '../../core/preferences/preferences.dart';
import '../../core/widgets/motion.dart';

/// A part of a page that opens and closes. Which ones are open is remembered
/// for all titles. What is inside is only made, and asked for, once it opens.
class Fold extends ConsumerWidget {
  const Fold(
    this.id,
    this.title, {
    super.key,
    this.icon,
    this.startsOpen = true,
    required this.builder,
  });

  /// Its name in the settings.
  final String id;
  final String title;
  final IconData? icon;
  final bool startsOpen;
  final WidgetBuilder builder;

  static Set<String> _read(String text) => {
    for (final id in text.split(','))
      if (id.isNotEmpty) id,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final changed = _read(ref.setting(Settings.foldsChanged));
    final open = startsOpen != changed.contains(id);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    void toggle() {
      Haptics.choose();
      // Another one may have changed since this was drawn.
      final changed = _read(
        ref.read(preferencesProvider).get(Settings.foldsChanged),
      );
      ref
          .change(
            Settings.foldsChanged,
            (changed.contains(id)
                    ? changed.difference({id})
                    : changed.union({id}))
                .join(','),
          )
          .ignore();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: toggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 18, gutter - 6, 12),
              child: Row(
                spacing: 12,
                children: [
                  if (icon != null) Icon(icon, size: 22, color: colors.primary),
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleLarge),
                  ),
                  AnimatedRotation(
                    turns: open ? .5 : 0,
                    duration: Motion.of(context, Motion.standard),
                    curve: Motion.settle,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.surfaceContainerHigh,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.expand_more_rounded,
                          size: 22,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: Motion.of(context, Motion.standard),
          curve: Motion.settle,
          alignment: Alignment.topCenter,
          child: open
              ? builder(context)
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
