import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../core/tracking/accounts.dart';
import '../../core/tracking/device_list.dart';
import '../../core/tracking/list_transfer.dart';
import '../../core/widgets/message_view.dart';
import 'settings_widgets.dart';
import 'transfer_sheet.dart';

/// Whether there is a list on this device, perhaps from before an account.
final _onDeviceProvider = FutureProvider.autoDispose<bool>(
  (ref) async => !await ref.watch(deviceListProvider).isEmpty,
);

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

  Future<String?> _export() async {
    final tracker = ref.read(mainTrackerProvider);
    final account = ref.read(signInProvider(tracker.id)).value?.account;
    final items = await _transfer.exportable(tracker);
    if (items.isEmpty) return 'There is nothing on your lists to export.';
    if (!mounted) return null;
    final choices = await chooseExport(context, tracker, items);
    if (choices == null) return null;
    final day = DateTime.now().toIso8601String().substring(0, 10);
    var count = 0;
    var private = 0;
    var unknown = 0;
    // The format has a file for each kind.
    for (final type in choices.types) {
      final list = ListTransfer.fileOf(type, items, choices);
      if (list.file.titles.isEmpty) continue;
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Save your ${type.name} list',
        fileName: '${tracker.id}-${type.name}-$day.xml',
        bytes: utf8.encode(list.file.write(userName: account?.name ?? '')),
        mimeType: 'text/xml',
      );
      if (saved == null) continue;
      count += list.file.titles.length;
      private += list.private;
      unknown += list.unknown;
    }
    if (count == 0) return null;
    return [
      'Saved ${countTitles(count)}.',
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
    return _ask(await _transfer.planImport(file, target));
  }

  Future<String?> _copy(Tracker from, Tracker to) async =>
      _ask(await _transfer.planCopy(from, to));

  Future<String?> _ask(TransferPlan plan) async {
    if (!mounted) return null;
    if (plan.all.isEmpty) {
      return 'There is nothing that ${plan.target.name} could take.';
    }
    final chosen = await chooseTransfer(context, plan);
    if (chosen != null) _transfer.run(chosen).ignore();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final connected = ref.watch(connectedTrackersProvider);
    final transfer = ref.watch(listTransferProvider);
    final main = ref.watch(mainTrackerProvider);
    final device = ref.watch(deviceListProvider);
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
      subtitle: _busy == title ? 'Getting your lists…' : subtitle,
      icon: icon,
      trailing: null,
      onTap: on(title, action),
    );

    return SettingsSection(
      'Move your lists',
      [
        if (transfer != null) _Progress(transfer),
        for (final from in [...connected, device])
          for (final to in connected)
            if (from != to &&
                (from != device ||
                    (ref.watch(_onDeviceProvider).value ?? false)))
              row(
                from == device
                    ? 'Copy the list of this device to ${to.name}'
                    : 'Copy ${from.name} to ${to.name}',
                'You choose what to take along',
                Icons.move_down_rounded,
                () => _copy(from, to),
              ),
        row(
          'Export to files',
          'From ${main.name}, whatever part you want',
          Icons.upload_file_rounded,
          _export,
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
            ? 'Filling ${target.listName}'
            : problem == null
            ? '${target.listTitle} is filled'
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
              '$done of ${countTitles(total)}.',
              if (running)
                'Takes ${roughTime(target.pace * (total - done))} more.',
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
