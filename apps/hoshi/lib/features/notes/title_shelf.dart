import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaEntry;

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/category_repository.dart';
import '../../core/database/database.dart' show Category;
import '../../core/note_repository.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/motion.dart';
import '../lists/list_picker.dart';
import 'note_view.dart';

/// What the person made of a title: the categories it is in, and their note.
class TitleShelf extends ConsumerWidget {
  const TitleShelf(this.titleKey, this.entry, {super.key});

  final TitleKey titleKey;
  final MediaEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = (sourceId: titleKey.sourceId, entryId: titleKey.entryId);
    final members = ref.watch(categoryMembersProvider).value ?? const {};
    final inside = [
      for (final category
          in ref.watch(categoriesProvider).value ?? const <Category>[])
        if (members[category.id]?.contains(member) ?? false) category,
    ];
    final note = ref.watch(noteProvider(titleKey)).value;
    void pick() => showListPicker(context, titleKey, entry).ignore();
    void write() =>
        context.push(Routes.note(titleKey, name: entry.title)).ignore();

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: isWide(context)
                ? WrapAlignment.start
                : WrapAlignment.center,
            children: [
              for (final category in inside)
                ActionChip(
                  avatar: const Icon(Icons.folder_rounded, size: 18),
                  label: Text(category.name),
                  onPressed: pick,
                ),
              ActionChip(
                avatar: Icon(
                  inside.isEmpty
                      ? Icons.create_new_folder_outlined
                      : Icons.edit_rounded,
                  size: 18,
                ),
                label: Text(
                  inside.isEmpty ? 'Add to a category' : 'Edit categories',
                ),
                onPressed: pick,
              ),
              if (note != null && note.isEmpty)
                ActionChip(
                  avatar: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('Add a note'),
                  onPressed: write,
                ),
            ],
          ),
          if (note != null && note.isNotEmpty) ...[
            const SizedBox(height: 14),
            _NoteCard(
              note,
              onEdit: write,
              onChanged: (text) => ref
                  .read(noteRepositoryProvider)
                  .write(titleKey, text)
                  .ignore(),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoteCard extends StatefulWidget {
  const _NoteCard(this.note, {required this.onEdit, required this.onChanged});

  final String note;
  final VoidCallback onEdit;
  final ValueChanged<String> onChanged;

  @override
  State<_NoteCard> createState() => _NoteCardState();
}

class _NoteCardState extends State<_NoteCard> {
  static const _height = 190.0;

  var _open = false;

  /// Roughly. Laying it out twice to find out would cost more than it is worth.
  bool get _long =>
      widget.note.length > 360 ||
      '\n'.allMatches(widget.note).length > 6 ||
      widget.note.contains('![');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = NoteText(widget.note, onChanged: widget.onChanged);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.sticky_note_2_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Your note', style: theme.textTheme.titleMedium),
                ),
                IconButton(
                  tooltip: 'Edit your note',
                  icon: const Icon(Icons.edit_rounded, size: 20),
                  onPressed: widget.onEdit,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: AnimatedSize(
                duration: Motion.of(context, Motion.standard),
                curve: Motion.settle,
                alignment: Alignment.topCenter,
                child: _open || !_long
                    ? text
                    : ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: _height),
                        child: ShaderMask(
                          blendMode: BlendMode.dstIn,
                          shaderCallback: (bounds) => const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [.75, 1],
                            colors: [Colors.white, Colors.transparent],
                          ).createShader(bounds),
                          child: SingleChildScrollView(
                            physics: const NeverScrollableScrollPhysics(),
                            child: text,
                          ),
                        ),
                      ),
              ),
            ),
            if (_long)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => setState(() => _open = !_open),
                  child: Text(_open ? 'Show less' : 'Show all of it'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
