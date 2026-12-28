import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/sources/extension_service.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import 'extension_providers.dart';
import 'repository_actions.dart';

/// The extensions made along with the app.
const hoshiRepositoryUrl =
    'https://raw.githubusercontent.com/Abenezer-Fekadu/Hoshi/main/extensions/index.json';

/// Where `dart run practice_site:serve` offers the starter extensions.
const practiceRepositoryUrl = 'http://localhost:8080/extensions/index.json';

Future<void> showRepositories(BuildContext context) => showFloatingSheet<void>(
  context,
  title: 'Repositories',
  subtitle: 'Places that offer extensions',
  icon: Icons.hub_rounded,
  builder: (_) => const _Repositories(),
);

class _Repositories extends ConsumerStatefulWidget {
  const _Repositories();

  @override
  ConsumerState<_Repositories> createState() => _RepositoriesState();
}

class _RepositoriesState extends ConsumerState<_Repositories> {
  final _address = TextEditingController();
  String? _error;
  var _busy = false;

  /// The address that was copied last.
  String? _copied;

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
    return SheetBody(
      actions: [
        FilledButton(
          onPressed: _busy ? null : _add,
          child: Text(_busy ? 'Adding…' : 'Add'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final repository in repositories) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(repository.name),
              subtitle: Text(repository.url),
            ),
            Wrap(
              spacing: 4,
              children: [
                for (final action in RepositoryAction.values)
                  TextButton.icon(
                    style: action == RepositoryAction.delete
                        ? TextButton.styleFrom(
                            foregroundColor: Theme.of(context)
                                .colorScheme
                                .error,
                          )
                        : null,
                    onPressed: () async {
                      await action.run(context, ref, repository);
                      // A message would be behind this sheet.
                      if (action == RepositoryAction.copy && mounted) {
                        setState(() => _copied = repository.url);
                      }
                    },
                    icon: Icon(action.icon, size: 18),
                    label: Text(switch (action) {
                      RepositoryAction.copy =>
                        _copied == repository.url ? 'Copied' : 'Copy',
                      RepositoryAction.open => 'Open',
                      RepositoryAction.delete => 'Delete',
                    }),
                  ),
              ],
            ),
          ],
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
    );
  }
}
