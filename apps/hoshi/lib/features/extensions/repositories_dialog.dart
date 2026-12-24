import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/sources/extension_service.dart';
import '../../core/widgets/message_view.dart';
import 'extension_providers.dart';

/// The extensions made along with the app.
const hoshiRepositoryUrl =
    'https://raw.githubusercontent.com/Abenezer-Fekadu/Hoshi/main/extensions/index.json';

/// Where `dart run practice_site:serve` offers the starter extensions.
const practiceRepositoryUrl = 'http://localhost:8080/extensions/index.json';

Future<void> showRepositoriesDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const _RepositoriesDialog(),
);

class _RepositoriesDialog extends ConsumerStatefulWidget {
  const _RepositoriesDialog();

  @override
  ConsumerState<_RepositoriesDialog> createState() =>
      _RepositoriesDialogState();
}

class _RepositoriesDialogState extends ConsumerState<_RepositoriesDialog> {
  final _address = TextEditingController();
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await ref.read(extensionServiceProvider).addRepository(_address.text);
    } on SourceException catch (e) {
      error = errorMessage(e);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) _address.clear();
  }

  @override
  Widget build(BuildContext context) {
    final repositories =
        ref.watch(repositoriesProvider).value ?? const <Repository>[];
    bool isMissing(String url) => !repositories.any((r) => r.url == url);
    return AlertDialog(
      title: const Text('Repositories'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final repository in repositories)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(repository.name),
                  subtitle: Text(repository.url),
                  trailing: IconButton(
                    tooltip: 'Remove ${repository.name}',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => ref
                        .read(extensionServiceProvider)
                        .removeRepository(repository.url),
                  ),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _address,
                autocorrect: false,
                keyboardType: TextInputType.url,
                onSubmitted: (_) => _busy ? null : _add(),
                decoration: InputDecoration(
                  labelText: 'Repository address',
                  hintText: 'https://…/index.json',
                  errorText: _error,
                  errorMaxLines: 3,
                ),
              ),
              if (isMissing(hoshiRepositoryUrl))
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          _address.text = hoshiRepositoryUrl;
                          _add();
                        },
                  child: const Text("Add Hoshi's own extensions"),
                ),
              // Only there while working on the app.
              if (kDebugMode && isMissing(practiceRepositoryUrl))
                TextButton(
                  onPressed: () => _address.text = practiceRepositoryUrl,
                  child: const Text('Use the practice site on this computer'),
                ),
              const SizedBox(height: 12),
              Text(
                'Only add repositories you trust: extensions are programs '
                'written by other people.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: _busy ? null : _add,
          child: Text(_busy ? 'Adding…' : 'Add'),
        ),
      ],
    );
  }
}
