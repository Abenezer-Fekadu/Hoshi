import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database.dart';
import '../../core/sources/extension_service.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../web/web_page.dart';

/// The page about a repository that people can read, for the [address] of its
/// index. That is the project for one at GitHub, and else the index itself.
Uri repositoryPage(String address) {
  final url = Uri.parse(address);
  final parts = url.pathSegments.where((part) => part.isNotEmpty).toList();
  return switch (url.host) {
    'raw.githubusercontent.com' || 'github.com' when parts.length >= 2 =>
      Uri.https('github.com', '/${parts[0]}/${parts[1]}'),
    final host when host.endsWith('.github.io') && parts.length >= 2 =>
      Uri.https('github.com', '/${host.split('.').first}/${parts.first}'),
    _ => url,
  };
}

/// What can be done with a repository.
enum RepositoryAction {
  copy('Copy the address', Icons.copy_rounded),
  open('Open its page', Icons.open_in_new_rounded),
  delete('Delete', Icons.delete_outline_rounded);

  const RepositoryAction(this.label, this.icon);

  final String label;
  final IconData icon;

  Future<void> run(
    BuildContext context,
    WidgetRef ref,
    Repository repository,
  ) async {
    switch (this) {
      case copy:
        await Clipboard.setData(ClipboardData(text: repository.url));
        if (context.mounted) showMessage(context, 'Address copied');
      case open:
        await openWebPage(
          context,
          repositoryPage(repository.url),
          title: repository.name,
        );
      case delete:
        final service = ref.read(extensionServiceProvider);
        if (await confirm(
          context,
          title: 'Delete ${repository.name}?',
          message:
              'Extensions you installed from it stay and keep working, but '
              'get no updates until you add it again.',
          action: 'Delete',
          icon: Icons.delete_rounded,
          danger: true,
        )) {
          await service.removeRepository(repository.url);
        }
    }
  }
}

/// The same as a menu.
class RepositoryMenu extends ConsumerWidget {
  const RepositoryMenu(this.repository, {super.key});

  final Repository repository;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      PopupMenuButton<RepositoryAction>(
        tooltip: 'More about ${repository.name}',
        icon: const Icon(Icons.more_vert_rounded),
        onSelected: (action) => action.run(context, ref, repository),
        itemBuilder: (_) => [
          for (final action in RepositoryAction.values)
            PopupMenuItem(
              value: action,
              child: Row(
                spacing: 14,
                children: [Icon(action.icon, size: 20), Text(action.label)],
              ),
            ),
        ],
      );
}
