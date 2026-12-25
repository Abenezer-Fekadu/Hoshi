import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/format.dart';
import '../../../core/log/app_log.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/providers.dart';
import '../../../core/sources/source_providers.dart';
import '../../../core/updates/updates.dart';
import '../../../core/widgets/floating_sheet.dart';
import '../../../core/widgets/message_view.dart';
import '../settings_widgets.dart';

final _logSizeProvider = FutureProvider.autoDispose<int>(
  (ref) => AppLog.instance.size(),
);

class AdvancedPage extends ConsumerWidget {
  const AdvancedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = ref.watch(_logSizeProvider).value ?? 0;
    return SettingsScaffold(
      title: 'Advanced',
      children: [
        SettingsSection(
          'Log',
          [
            const ToggleRow(
              Settings.keepLog,
              'Keep a log',
              subtitle:
                  'Writes to a file what goes wrong, so that it is still '
                  'there after a crash',
            ),
            const ToggleRow(
              Settings.logRequests,
              'Include requests',
              subtitle: 'Which addresses were asked, and how they answered',
            ),
            LinkRow(
              'Show the log',
              subtitle: ref.setting(Settings.keepLog)
                  ? 'Up to 2 MB, the oldest goes first'
                  : 'Since Hoshi was opened',
              onTap: () => context.push(Routes.log),
            ),
            LinkRow(
              'Save to a file',
              subtitle: 'To send it to somebody who can help',
              icon: Icons.ios_share_rounded,
              onTap: () => saveLog(context, ref),
            ),
            LinkRow(
              'Delete the log',
              subtitle: size == 0 ? null : formatBytes(size),
              icon: null,
              onTap: () async {
                await AppLog.instance.clear();
                ref.invalidate(_logSizeProvider);
                if (context.mounted) showMessage(context, 'Log deleted');
              },
            ),
          ],
          note:
              'It stays on this device until you save it somewhere yourself. '
              'Sign-ins are left out. Names of titles and sites can be in it, '
              'so look through it before you give it away.',
        ),
        const SettingsSection('Drawing', [
          ToggleRow(
            Settings.performanceOverlay,
            'Show frame times',
            subtitle:
                'Two graphs on top of the app. High bars mean it stutters',
          ),
        ]),
        SettingsSection('When something is stuck', [
          LinkRow(
            'Restart extensions',
            subtitle: 'They forget what they had loaded',
            icon: Icons.restart_alt_rounded,
            onTap: () {
              ref
                ..invalidate(sourceProvider)
                ..invalidate(detailsProvider);
              showMessage(context, 'Extensions restarted');
            },
          ),
          LinkRow(
            'Tidy the database',
            subtitle: 'Checks it and gives back unused space',
            icon: Icons.cleaning_services_rounded,
            onTap: () => _tidy(context, ref),
          ),
          LinkRow(
            'Reset all settings',
            subtitle: 'Your lists, history and extensions stay',
            icon: null,
            onTap: () => _reset(context, ref),
          ),
        ]),
      ],
    );
  }

  static Future<void> _tidy(BuildContext context, WidgetRef ref) async {
    String message;
    try {
      final database = ref.read(databaseProvider);
      final check = await database
          .customSelect('PRAGMA quick_check')
          .getSingle();
      final answer = '${check.data.values.first}';
      if (answer == 'ok') {
        await database.customStatement('VACUUM');
        message = 'The database is in order';
      } else {
        debugPrint('The database is damaged: $answer');
        message =
            'The database is damaged. Make a backup under Data and storage, '
            'then install Hoshi again';
      }
    } on Object catch (error) {
      message = errorMessage(error);
    }
    if (context.mounted) showMessage(context, message);
  }

  static Future<void> _reset(BuildContext context, WidgetRef ref) async {
    if (!await confirm(
      context,
      title: 'Reset all settings?',
      message:
          'Everything under Settings is as it was when you installed Hoshi. '
          'You stay signed in, and your lists, history, downloads and '
          'extensions are kept.',
      action: 'Reset',
      icon: Icons.settings_backup_restore_rounded,
      danger: true,
    )) {
      return;
    }
    await ref.read(preferencesProvider.notifier).reset();
    if (context.mounted) showMessage(context, 'Settings reset');
  }
}

/// Writes the log where the person wants it, with what one has to know first.
Future<void> saveLog(BuildContext context, WidgetRef ref) async {
  try {
    final version = await ref.read(appVersionProvider.future);
    final text = [
      'Hoshi $version on ${Platform.operatingSystem} '
          '${Platform.operatingSystemVersion}',
      'Saved ${DateTime.now().toIso8601String()}',
      '',
      await AppLog.instance.read(),
    ].join('\n');
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final saved = await FilePicker.saveFile(
      dialogTitle: 'Save the log',
      fileName: 'hoshi-log-$day.txt',
      bytes: utf8.encode(text),
      mimeType: 'text/plain',
    );
    if (saved != null && context.mounted) showMessage(context, 'Log saved');
  } on Object catch (error) {
    if (context.mounted) showMessage(context, errorMessage(error));
  }
}

Future<void> copyLog(BuildContext context, List<LogEntry> entries) async {
  await Clipboard.setData(ClipboardData(text: entries.join('\n')));
  if (context.mounted) showMessage(context, 'Copied');
}
