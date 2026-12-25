import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/tracking/accounts.dart';
import '../../core/tracking/list_transfer.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import 'settings_widgets.dart';

/// Lists to and from files, and from one tracker to another.
class ListTransferSection extends ConsumerStatefulWidget {
  const ListTransferSection({super.key});

  @override
  ConsumerState<ListTransferSection> createState() =>
      _ListTransferSectionState();
}

class _ListTransferSectionState extends ConsumerState<ListTransferSection> {
  /// What is being prepared, if anything.
  String? _busy;

  ListTransfer get _transfer => ref.read(listTransferProvider.notifier);

  Future<void> _run(String what, Future<String?> Function() action) async {
    setState(() => _busy = what);
    String? message;
    try {
      message = await action();
    } on Object catch (error) {
      message = errorMessage(error);
    }
    if (!mounted) return;
    setState(() => _busy = null);
    if (message != null) showMessage(context, message);
  }

  Future<String?> _export(MediaType type) async {
    final tracker = ref.read(mainTrackerProvider);
    final account = ref.read(signInProvider(tracker.id)).value?.account;
    final (:file, :private, :unknown) = await _transfer.export(tracker, type);
    final count = file.titles.length;
    if (count == 0) return 'There is nothing on this list to export.';
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final saved = await FilePicker.saveFile(
      dialogTitle: 'Save your ${type.name} list',
      fileName: '${tracker.id}-${type.name}-$day.xml',
      bytes: utf8.encode(file.write(userName: account?.name ?? '')),
      mimeType: 'text/xml',
    );
    if (saved == null) return null;
    return [
      'Saved ${_titles(count)}.',
      if (private > 0) 'Left out $private private.',
      if (unknown > 0) 'Left out $unknown that MyAnimeList does not have.',
    ].join(' ');
  }

  Future<String?> _import() async {
    // Not limited to XML: some phones do not know what kind of file it is.
    final picked = await FilePicker.pickFile(dialogTitle: 'Choose a list');
    if (picked == null) return null;
    final file = ListTransfer.read(await picked.readAsBytes());
    final target = ref.read(mainTrackerProvider);
    return _ask(
      await _transfer.planImport(file, target),
      'Import into ${target.name}?',
      'Import',
    );
  }

  Future<String?> _copy(Tracker from, Tracker to) async =>
      _ask(await _transfer.planCopy(from, to), 'Copy to ${to.name}?', 'Copy');

  Future<String?> _ask(TransferPlan plan, String title, String action) async {
    if (!mounted) return null;
    final TransferPlan(:target, :added, :changed, :same) = plan;
    final leftOut = [
      if (plan.private > 0)
        '${_titles(plan.private)} you keep private '
            '${plan.private == 1 ? 'is' : 'are'} left out.',
      if (plan.unknown > 0)
        '${_titles(plan.unknown)} that ${target.name} does not have '
            '${plan.unknown == 1 ? 'is' : 'are'} left out.',
    ].join(' ');
    if (plan.items.isEmpty) {
      return 'Your ${target.name} list already has all of it. $leftOut'.trim();
    }
    final accepted = await confirm(
      context,
      title: title,
      message: [
        [
          if (added > 0) 'Adds ${_titles(added)}.',
          if (changed > 0) 'Brings ${_titles(changed)} up to date.',
          if (same > 0) '${_titles(same)} already there.',
        ].join(' '),
        if (leftOut.isNotEmpty) leftOut,
        'Nothing is removed or set back. It takes ${_time(plan.estimate)}; '
            'keep Hoshi open meanwhile.',
      ].join('\n\n'),
      action: action,
      icon: Icons.move_down_rounded,
    );
    if (accepted) _transfer.run(plan).ignore();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final connected = ref.watch(connectedTrackersProvider);
    final transfer = ref.watch(listTransferProvider);
    final main = ref.watch(mainTrackerProvider);
    if (connected.isEmpty) return const SizedBox();
    VoidCallback? on(String what, Future<String?> Function() action) =>
        _busy != null || (transfer?.running ?? false)
        ? null
        : () => _run(what, action);
    LinkRow row(
      String title,
      String subtitle,
      IconData icon,
      Future<String?> Function() action,
    ) => LinkRow(
      title,
      subtitle: _busy == title ? 'Comparing your lists…' : subtitle,
      icon: icon,
      onTap: on(title, action),
    );

    return SettingsSection(
      'Move your lists',
      [
        if (transfer != null) _Progress(transfer),
        for (final from in connected)
          for (final to in connected)
            if (from != to)
              row(
                'Copy ${from.name} to ${to.name}',
                'Adds what ${to.name} is missing',
                Icons.move_down_rounded,
                () => _copy(from, to),
              ),
        for (final type in MediaType.values)
          LinkRow(
            'Export ${type.name} list',
            subtitle: _busy == type.name
                ? 'Getting your list…'
                : 'From ${main.name}, to a file',
            icon: Icons.upload_file_rounded,
            onTap: on(type.name, () => _export(type)),
          ),
        row(
          'Import a list',
          'From a file, into ${main.name}',
          Icons.download_rounded,
          _import,
        ),
      ],
      note:
          'Files are in the format of MyAnimeList, which AniList and other '
          'services also read. For a list of many hundreds, importing the file '
          'on the website of the service is quicker.',
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress(this.transfer);

  final Transfer transfer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Transfer(:target, :total, :done, :failed, :running, :problem) =
        transfer;
    final notifier = ref.read(listTransferProvider.notifier);
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      title: Text(
        running
            ? 'Filling your ${target.name} list'
            : problem == null
            ? 'Your ${target.name} list is filled'
            : 'Not finished',
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          if (running) ...[
            LinearProgressIndicator(
              value: total == 0 ? null : done / total,
              borderRadius: BorderRadius.circular(4),
              minHeight: 6,
            ),
            const SizedBox(height: 8),
          ],
          Text(
            [
              '$done of ${_titles(total)}.',
              if (running) 'Takes ${_time(target.pace * (total - done))} more.',
              if (failed > 0) '${target.name} did not accept $failed.',
              ?problem,
            ].join(' '),
          ),
        ],
      ),
      trailing: running
          ? TextButton(onPressed: notifier.stop, child: const Text('Stop'))
          : IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close_rounded),
              onPressed: notifier.dismiss,
            ),
    );
  }
}

String _titles(int count) => count == 1 ? '1 title' : '$count titles';

String _time(Duration time) => switch (time.inSeconds / 60) {
  < 1 => 'less than a minute',
  < 1.5 => 'a minute',
  final minutes => '${minutes.round()} minutes',
};
