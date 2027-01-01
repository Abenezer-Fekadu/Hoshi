import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/theme.dart';
import '../preferences/preferences.dart';
import 'floating.dart';
import 'fold.dart';

/// The heading of a main screen, with optional controls on the right.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
    this.back = false,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;

  /// For pages that open on top of the main screens.
  final bool back;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(gutter, 22, gutter, 16),
    child: SizedBox(
      height: 44,
      child: Row(
        children: [
          if (back) ...[
            FloatingIconButton(
              icon: Icons.arrow_back_rounded,
              label: 'Back',
              onTap: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 14),
          ],
          if (leading != null) ...[leading!, const SizedBox(width: 14)],
          Expanded(
            // Smaller on a narrow phone, instead of cut off.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                maxLines: 1,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    ),
  );
}

/// Keeps pages made of rows from stretching across a wide window.
class PageColumn extends StatelessWidget {
  const PageColumn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: child,
      ),
    ),
  );
}

/// Switches every screen between anime and manga together.
class MediaTypeSwitch extends ConsumerWidget {
  const MediaTypeSwitch({super.key, this.optionWidth = 76});

  final double optionWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PillSwitch(
    options: const {MediaType.anime: 'Anime', MediaType.manga: 'Manga'},
    optionWidth: optionWidth,
    value: ref.setting(Settings.mediaType),
    onChanged: (type) => ref.change(Settings.mediaType, type),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.text, {
    super.key,
    this.trailing,
    this.open,
    this.onFold,
  });

  final String text;
  final Widget? trailing;

  /// Whether what is under it can be seen, where it can be folded away.
  final bool? open;
  final VoidCallback? onFold;

  @override
  Widget build(BuildContext context) => onFold == null
      ? _row(context)
      : Semantics(
          button: true,
          expanded: open,
          child: InkWell(onTap: onFold, child: _row(context)),
        );

  Widget _row(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(gutter, 24, gutter, 12),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleLarge),
        ),
        ?trailing,
        if (open case final open?)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: FoldArrow(open: open),
          ),
      ],
    ),
  );
}
