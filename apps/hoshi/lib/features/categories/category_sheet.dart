import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/category_repository.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';

/// Puts a title in the person's categories. For the corner of its page.
class CategoryButton extends ConsumerWidget {
  const CategoryButton(this.title, {super.key, this.onAdded});

  final CategoryMember title;

  /// Called when the title is put in a category.
  final VoidCallback? onAdded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inside = (ref.watch(categoryMembersProvider).value ?? const {}).values
        .any((titles) => titles.contains(title));
    return FloatingIconButton(
      icon: inside ? Icons.folder_rounded : Icons.create_new_folder_outlined,
      label: 'Categories',
      onTap: () => showFloatingSheet<void>(
        context,
        title: 'Categories',
        builder: (_) => _Picker(title, onAdded),
      ),
    );
  }
}

class _Picker extends ConsumerWidget {
  const _Picker(this.title, this.onAdded);

  final CategoryMember title;
  final VoidCallback? onAdded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final members = ref.watch(categoryMembersProvider).value ?? const {};
    final repository = ref.watch(categoryRepositoryProvider);
    void put(int category, bool inside) {
      repository.put(title, category, inside: inside);
      if (inside) onAdded?.call();
    }

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      children: [
        for (final category in categories)
          CheckboxListTile(
            title: Text(category.name),
            value: members[category.id]?.contains(title) ?? false,
            onChanged: (inside) => put(category.id, inside!),
          ),
        ListTile(
          leading: const Icon(Icons.add_rounded),
          title: const Text('New category'),
          onTap: () async {
            final name = await askCategoryName(context);
            if (name != null) put(await repository.create(name), true);
          },
        ),
      ],
    );
  }
}

/// Returns a name that is not empty, or null.
Future<String?> askCategoryName(BuildContext context, {String? current}) =>
    showDialog<String>(context: context, builder: (_) => _NameDialog(current));

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.current);

  final String? current;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.current == null ? 'New category' : 'Rename category'),
    content: TextField(
      controller: _name,
      autofocus: true,
      maxLength: 40,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(labelText: 'Name'),
      onSubmitted: (_) => _done(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _done,
        child: Text(widget.current == null ? 'Create' : 'Rename'),
      ),
    ],
  );
}
