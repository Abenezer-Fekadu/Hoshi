import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show RemoteFile;

import '../../app/card_style.dart';
import '../../app/links.dart';
import '../../core/widgets/remote_image.dart';
import '../web/web_page.dart';
import 'markdown_edit.dart';

/// Markdown in the look of the app.
class NoteText extends ConsumerWidget {
  const NoteText(this.text, {super.key, this.onChanged});

  final String text;

  /// Lets the boxes in it be ticked.
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final words = theme.textTheme;
    final body = words.bodyLarge!;
    final boxes = countBoxes(text);
    // They are drawn one after the other, from the first again each time.
    var drawn = 0;
    return MarkdownBody(
      data: text,
      softLineBreak: true,
      onTapLink: (_, href, _) => _open(context, href),
      checkboxBuilder: (checked) {
        final index = boxes == 0 ? 0 : drawn++ % boxes;
        return Semantics(
          checked: checked,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onChanged == null
                ? null
                : () => onChanged!(toggleBox(text, index, checked: checked)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 6, 10, 0),
              child: Icon(
                checked
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: 22,
                color: checked ? colors.primary : colors.onSurfaceVariant,
              ),
            ),
          ),
        );
      },
      // A note may come from a backup, so it cannot show files of the device.
      imageBuilder: (uri, _, alt) => uri.isScheme('https')
          ? ClipRRect(
              borderRadius: context.corner(14),
              child: Image(
                image: remoteImageProvider(RemoteFile(uri)),
                semanticLabel: alt,
                errorBuilder: (_, _, _) => Text(alt ?? '$uri'),
              ),
            )
          : Text(alt ?? '$uri'),
      styleSheet: MarkdownStyleSheet(
        p: body,
        a: body.copyWith(
          color: colors.primary,
          decoration: TextDecoration.underline,
          decorationColor: colors.primary,
        ),
        h1: words.titleLarge,
        h2: words.titleMedium?.copyWith(fontSize: 19),
        h3: words.titleMedium,
        h4: words.titleSmall,
        h5: words.titleSmall,
        h6: words.titleSmall,
        em: const TextStyle(fontStyle: FontStyle.italic),
        strong: const TextStyle(fontWeight: FontWeight.w800),
        del: const TextStyle(decoration: TextDecoration.lineThrough),
        code: body.copyWith(
          fontFamily: 'monospace',
          fontSize: 14,
          backgroundColor: colors.surfaceContainerHighest,
        ),
        blockSpacing: 10,
        listIndent: 26,
        listBullet: body.copyWith(color: colors.primary),
        tableHead: body.copyWith(fontWeight: FontWeight.w800),
        tableBody: body,
        tableBorder: TableBorder.all(color: colors.outlineVariant),
        tableCellsPadding: const EdgeInsets.all(8),
        blockquote: body.copyWith(color: colors.onSurfaceVariant),
        blockquotePadding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
        blockquoteDecoration: BoxDecoration(
          border: Border(left: BorderSide(color: colors.primary, width: 3)),
        ),
        codeblockPadding: const EdgeInsets.all(12),
        codeblockDecoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: context.corner(12),
        ),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
      ),
    );
  }

  void _open(BuildContext context, String? href) {
    final link = Uri.tryParse(href ?? '');
    if (link == null || !(link.isScheme('https') || link.isScheme('http'))) {
      return;
    }
    if (siteLink(link) case final location?) {
      context.push(location).ignore();
    } else {
      openWebPage(context, link).ignore();
    }
  }
}
