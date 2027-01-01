import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../../app/router.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/backup/kept_backups.dart';
import '../../../core/cache/caches.dart';
import '../../../core/downloads/downloads.dart';
import '../../../core/format.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/tracking/my_list.dart';
import '../../../core/widgets/floating_sheet.dart';
import '../../../core/widgets/message_view.dart';
import '../../about/help.dart';
import '../../history/clear_history.dart';
import '../settings_topic.dart';
import '../settings_widgets.dart';
import '../transfer_sheet.dart' show countTitles;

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
    final parts = await _chooseParts(
      context,
      title: 'Back up',
      message: 'Choose what goes into the file',
      action: 'Save to a file',
      offered: BackupPart.all,
    );
    if (parts == null) return null;
    return _save(await ref.read(backupServiceProvider).create(parts: parts));
  }

  Future<String?> _save(String text, [DateTime? made]) async {
    final day = (made ?? DateTime.now()).toIso8601String().substring(0, 10);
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
    return file == null ? null : _restoreFrom(await file.readAsBytes());
  }

  Future<String?> _restoreFrom(List<int> bytes) async {
    final service = ref.read(backupServiceProvider);
    final backup = service.read(bytes);
    if (!mounted) return null;
    final when = MaterialLocalizations.of(context)
        .formatMediumDate(backup.createdAt);
    final parts = await _chooseParts(
      context,
      title: 'Restore this backup?',
      message:
          'From $when. It is added to what is here. Extensions are programs, '
          'so only restore a backup you made yourself.',
      action: 'Restore',
      offered: backup.parts,
      noteOf: (part) => switch (part) {
        BackupPart.library =>
          '${countTitles(backup.titles)}, ${backup.categories} '
              '${backup.categories == 1 ? 'list' : 'lists'} of your own',
        BackupPart.history => '${backup.units} episodes and chapters',
        BackupPart.extensions => '${backup.extensions} extensions',
        BackupPart.settings => null,
      },
    );
    if (parts == null) return null;
    await ref.read(keptBackupsProvider.notifier).make(beforeRestore: true);
    await service.restore(backup.only(parts));
    await ref.read(preferencesProvider.notifier).reload();
    // The list of this device is part of it.
    MediaType.values.map(myListProvider.call).forEach(ref.invalidate);
    return 'Backup restored. What was here before is under Kept backups';
  }

  Future<void> _openKept(KeptBackup backup) async {
    final kept = ref.read(keptBackupsProvider.notifier);
    final action = await showFloatingSheet<Future<String?> Function()>(
      context,
      title: formatMoment(context, backup.at),
      subtitle: formatBytes(backup.bytes),
      icon: Icons.settings_backup_restore_rounded,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        children: [
          ListTile(
            leading: const Icon(Icons.settings_backup_restore_rounded),
            title: const Text('Restore'),
            onTap: () => Navigator.pop(
              context,
              () async => _restoreFrom(await kept.read(backup)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.upload_file_rounded),
            title: const Text('Save to a file'),
            onTap: () => Navigator.pop(
              context,
              () async =>
                  _save(utf8.decode(await kept.read(backup)), backup.at),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.delete_rounded),
            title: const Text('Delete'),
            onTap: () => Navigator.pop(context, () async {
              await kept.remove(backup);
              return 'Backup deleted';
            }),
          ),
        ],
      ),
    );
    if (action != null) await _run(action);
  }

  @override
  Widget build(BuildContext context) {
    final downloads = ref.watch(downloadsProvider).value ?? const [];
    final kept = ref.watch(keptBackupsProvider).value ?? const [];
    final bytes = downloads.fold(0, (sum, item) => sum + item.row.bytes);
    return SettingsScaffold(
      title: 'Data and storage',
      help: HelpTopic.backups,
      children: [
        SettingsSection(
          'Backup',
          [
            LinkRow(
              'Back up',
              subtitle: 'Save a copy to a file',
              icon: Icons.upload_file_rounded,
              trailing: null,
              onTap: _busy ? null : () => _run(_backUp),
            ),
            LinkRow(
              'Restore',
              subtitle: 'From a backup file',
              icon: Icons.settings_backup_restore_rounded,
              trailing: null,
              onTap: _busy ? null : () => _run(_restore),
            ),
            LinkRow(
              'AniList and MyAnimeList lists',
              icon: Icons.move_down_rounded,
              subtitle: 'Export, import or copy them',
              onTap: () =>
                  context.push(Routes.openSettings(SettingsTopic.tracking)),
            ),
          ],
          note:
              'It holds your saved titles, lists, history, extensions and '
              'settings. Not your sign-in, which would give anybody with '
              'the file your account, and not your downloads.',
        ),
        SettingsSection(
          'Kept backups',
          [
            PillRow(Settings.autoBackup, 'Automatically', {
              for (final often in AutoBackup.values) often: often.label,
            }, icon: Icons.event_repeat_rounded),
            LinkRow(
              'Make one now',
              icon: Icons.add_rounded,
              trailing: null,
              onTap: _busy
                  ? null
                  : () => _run(() async {
                      await ref.read(keptBackupsProvider.notifier).make();
                      return 'Backup kept';
                    }),
            ),
            for (final backup in kept)
              LinkRow(
                formatMoment(context, backup.at),
                icon: Icons.history_rounded,
                subtitle: [
                  formatBytes(backup.bytes),
                  if (backup.beforeRestore) 'before restoring',
                ].join(', '),
                onTap: _busy ? null : () => _openKept(backup),
              ),
          ],
          note:
              'The last ${KeptBackups.most} stay on this device. They are '
              'removed together with Hoshi, so save one to a file before you '
              'change phones.',
          icon: Icons.history_rounded,
        ),
        SettingsSection('Space', [
          LinkRow(
            'Downloads',
            icon: Icons.download_rounded,
            subtitle: formatBytes(bytes),
            onTap: () => context.push(Routes.downloads),
          ),
          LinkRow(
            'Covers, pages and more',
            icon: Icons.photo_library_rounded,
            subtitle: switch (ref.watch(cacheUseProvider).value) {
              final use? =>
                '${formatBytes(use.values.fold(0, (sum, one) => sum + one.bytes))}'
                    ' kept to be quicker',
              null => 'Set limits, or clear it',
            },
            onTap: () async {
              await context.push(Routes.storage);
              if (mounted) ref.invalidate(cacheUseProvider);
            },
          ),
        ], icon: Icons.pie_chart_rounded),
        SettingsSection('History', [
          LinkRow(
            'Clear history',
            subtitle: 'The last hour, or all of it',
            trailing: null,
            danger: true,
            icon: Icons.delete_sweep_rounded,
            onTap: () => showClearHistory(context, ref),
          ),
        ]),
      ],
    );
  }
}

/// Null when the person changed their mind.
Future<Set<BackupPart>?> _chooseParts(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required Set<BackupPart> offered,
  String? Function(BackupPart part)? noteOf,
}) {
  final chosen = {...offered};
  return showFloatingSheet<Set<BackupPart>>(
    context,
    title: title,
    icon: Icons.inventory_2_rounded,
    builder: (_) => StatefulBuilder(
      builder: (context, setState) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(message),
          ),
          for (final part in offered)
            CheckboxListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(part.label),
              subtitle: switch (noteOf?.call(part)) {
                final note? => Text(note),
                _ => null,
              },
              value: chosen.contains(part),
              onChanged: (on) =>
                  setState(() => on! ? chosen.add(part) : chosen.remove(part)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: FilledButton(
              onPressed: chosen.isEmpty
                  ? null
                  : () => Navigator.pop(context, chosen),
              child: Text(action),
            ),
          ),
        ],
      ),
    ),
  );
}
