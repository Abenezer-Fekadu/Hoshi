import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/updates/release.dart';
import '../../core/updates/updates.dart';

/// The notes of one version under its number and date.
class ReleaseNotes extends ConsumerWidget {
  const ReleaseNotes(this.release, {super.key});

  final Release release;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final installed = ref.watch(appVersionProvider).value;
    final date = release.publishedAt?.toLocal();
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          spacing: 10,
          children: [
            Text('${release.version}', style: theme.textTheme.titleLarge),
            if (installed != null && release.version >= installed)
              _Label(release.version > installed ? 'New' : 'Installed'),
            const Spacer(),
            if (date != null)
              Text(
                MaterialLocalizations.of(context).formatShortDate(date),
                style: TextStyle(color: muted),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (release.notes.isEmpty)
          Text('No notes for this version.', style: TextStyle(color: muted))
        else
          NotesText(release.notes),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: ShapeDecoration(
        color: colors.secondaryContainer,
        shape: const StadiumBorder(),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: colors.primary,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Draws the part of Markdown that `CHANGELOG.md` uses: headings, lists,
/// paragraphs over several lines, and bold text.
class NotesText extends StatelessWidget {
  const NotesText(this.notes, {super.key});

  final String notes;

  static final _heading = RegExp(r'^#+\s+(.*)$');
  static final _bullet = RegExp(r'^\s*[-*]\s+(.*)$');
  static final _bold = RegExp(r'\*\*(.+?)\*\*');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blocks = <({String kind, String text})>[];
    var open = false;
    for (final line in notes.split('\n')) {
      if (line.trim().isEmpty) {
        open = false;
      } else if (_heading.firstMatch(line) case final match?) {
        blocks.add((kind: 'heading', text: match[1]!));
        open = false;
      } else if (_bullet.firstMatch(line) case final match?) {
        blocks.add((kind: 'bullet', text: match[1]!));
        open = true;
      } else if (open) {
        final last = blocks.removeLast();
        blocks.add((kind: last.kind, text: '${last.text} ${line.trim()}'));
      } else {
        blocks.add((kind: 'text', text: line.trim()));
        open = true;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (:kind, :text) in blocks)
          Padding(
            padding: EdgeInsets.only(top: kind == 'heading' ? 12 : 6),
            child: switch (kind) {
              'heading' => Text(text, style: theme.textTheme.titleMedium),
              'bullet' => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 8, 12, 0),
                    child: CircleAvatar(
                      radius: 3,
                      backgroundColor: theme.colorScheme.primary,
                    ),
                  ),
                  Expanded(child: Text.rich(_spans(text))),
                ],
              ),
              _ => Text.rich(_spans(text)),
            },
          ),
      ],
    );
  }

  static TextSpan _spans(String text) {
    final spans = <TextSpan>[];
    text.splitMapJoin(
      _bold,
      onMatch: (match) {
        spans.add(
          TextSpan(
            text: match[1],
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        );
        return '';
      },
      onNonMatch: (plain) {
        spans.add(TextSpan(text: plain));
        return '';
      },
    );
    return TextSpan(children: spans);
  }
}
