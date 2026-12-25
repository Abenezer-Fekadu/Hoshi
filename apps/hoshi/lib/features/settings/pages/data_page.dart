import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/downloads/downloads.dart';
import '../../../core/format.dart';
import '../../../core/library_repository.dart';
import '../../../core/local/local_library.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/widgets/floating_sheet.dart';
import '../../../core/widgets/image_store.dart';
import '../../../core/widgets/message_view.dart';
import '../settings_topic.dart';
import '../settings_widgets.dart';

class DataPage extends ConsumerStatefulWidget {
  const DataPage({super.key});

  @override
  ConsumerState<DataPage> createState() => _DataPageState();
}

class _DataPageState extends ConsumerState<DataPage> {
  var _busy = false;

  Future<void> _run(Future<String?> Function() action) async {
    setState(() => _busy = true);
    String? message;
    try {
      message = await action();
    } on Object catch (error) {
      message = errorMessage(error);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (message != null) showMessage(context, message);
  }

  Future<String?> _backUp() async {
    final text = await ref.read(backupServiceProvider).create();
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final saved = await FilePicker.saveFile(
      dialogTitle: 'Save the backup',
      fileName: 'hoshi-$day.json',
      bytes: utf8.encode(text),
      mimeType: 'application/json',
    );
    return saved == null ? null : 'Backup saved';
  }

  Future<String?> _restore() async {
    // Not limited to JSON: some phones do not know what kind of file it is.
    final file = await FilePicker.pickFile(dialogTitle: 'Choose a backup');
    if (file == null) return null;
    final service = ref.read(backupServiceProvider);
    final backup = service.read(await file.readAsBytes());
    if (!mounted) return null;
    final when = MaterialLocalizations.of(context)
        .formatMediumDate(backup.createdAt);
    final accepted = await confirm(
      context,
      title: 'Restore this backup?',
      message:
          'From $when, with ${backup.titles} saved titles, your place in '
          '${backup.units} episodes and chapters, ${backup.categories} '
          'lists and ${backup.extensions} extensions.\n\n'
          'It is added to what is here. Extensions are programs, so only '
          'restore a backup you made yourself.',
      action: 'Restore',
      icon: Icons.settings_backup_restore_rounded,
    );
    if (!accepted) return null;
    await service.restore(backup);
    await ref.read(preferencesProvider.notifier).reload();
    return 'Backup restored';
  }

  @override
  Widget build(BuildContext context) {
    final downloads = ref.watch(downloadsProvider).value ?? const [];
    final bytes = downloads.fold(0, (sum, item) => sum + item.row.bytes);
    return SettingsScaffold(
      title: 'Data and storage',
      children: [
        SettingsSection(
          'Backup',
          [
            LinkRow(
              'Back up',
              subtitle: 'Save a copy to a file',
              icon: Icons.upload_file_rounded,
              onTap: _busy ? null : () => _run(_backUp),
            ),
            LinkRow(
              'Restore',
              subtitle: 'From a backup file',
              icon: Icons.settings_backup_restore_rounded,
              onTap: _busy ? null : () => _run(_restore),
            ),
            LinkRow(
              'AniList and MyAnimeList lists',
              subtitle: 'Export, import or copy them under Tracking',
              onTap: () =>
                  context.go(Routes.settingsOf(SettingsTopic.tracking)),
            ),
          ],
          note:
              'It holds your saved titles, lists, history, extensions and '
              'settings. Not your sign-in, which would give anybody with '
              'the file your account, and not your downloads.',
        ),
        SettingsSection('Space', [
          LinkRow(
            'Downloads',
            subtitle: formatBytes(bytes),
            onTap: () => context.push(Routes.downloads),
          ),
          LinkRow(
            'Clear images',
            subtitle: 'Covers and pages are loaded again when needed',
            icon: null,
            onTap: () => _run(() async {
              PaintingBinding.instance.imageCache.clear();
              await Future.wait([
                coverStore.emptyCache(),
                pageStore.emptyCache(),
                ref.read(unpackerProvider).clear(),
              ]);
              return 'Images cleared';
            }),
          ),
        ]),
        SettingsSection('History', [
          LinkRow(
            'Clear history',
            subtitle: 'Forgets your place in every episode and chapter',
            icon: null,
            onTap: () => _run(() async {
              final library = ref.read(libraryRepositoryProvider);
              if (!await confirm(
                context,
                title: 'Clear history?',
                message:
                    'Your place in every episode and chapter is forgotten. '
                    'Your lists are kept.',
                action: 'Clear history',
                icon: Icons.history_toggle_off_rounded,
                danger: true,
              )) {
                return null;
              }
              await library.clearHistory();
              return 'History cleared';
            }),
          ),
        ]),
      ],
    );
  }
}
