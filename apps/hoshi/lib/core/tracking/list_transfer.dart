import 'dart:async';
import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'accounts.dart';
import 'catalogue_providers.dart';
import 'my_list.dart';

/// What one title would get at the list that is being filled.
class TransferItem {
  const TransferItem(this.type, this.id, this.from, this.to, {this.media});

  final MediaType type;

  /// The title's number at that service.
  final int id;
  final ListEntry from;

  /// Null when it is not on the list yet.
  final ListEntry? to;

  /// Null for a title in a file that the catalogue does not have.
  final CatalogMedia? media;
}

/// Worked out before anything is sent, so that the person can agree to it.
class TransferPlan {
  const TransferPlan(
    this.target,
    this.items, {
    this.source,
    this.same = 0,
    this.private = 0,
    this.unknown = 0,
  });

  final Tracker target;

  /// Null for a file.
  final Tracker? source;
  final List<TransferItem> items;

  /// Titles that need nothing.
  final int same;

  /// Titles that are left out, because the other service would show them.
  final int private;

  /// Titles that the other service does not have.
  final int unknown;

  int get added => items.where((item) => item.to == null).length;
  int get changed => items.length - added;

  Duration get estimate => target.pace * items.length;
}

/// A transfer that is running or has ended.
class Transfer {
  const Transfer(
    this.target, {
    required this.total,
    this.done = 0,
    this.failed = 0,
    this.running = true,
    this.problem,
  });

  final Tracker target;
  final int total;
  final int done;

  /// How many of those the service did not accept.
  final int failed;
  final bool running;

  /// Why it ended early.
  final String? problem;

  Transfer copyWith({int? done, int? failed, bool? running, String? problem}) =>
      Transfer(
        target,
        total: total,
        done: done ?? this.done,
        failed: failed ?? this.failed,
        running: running ?? this.running,
        problem: problem ?? this.problem,
      );
}

/// A list as a file, and what could not be part of it.
typedef ExportedList = ({ListFile file, int private, int unknown});

/// How long to wait before trying again. Replaced in tests.
final transferPauseProvider = Provider<Future<void> Function(Duration)>(
  (ref) => Future<void>.delayed,
);

final listTransferProvider = NotifierProvider<ListTransfer, Transfer?>(
  ListTransfer.new,
);

/// Brings whole lists from one service to another, or to and from a file.
///
/// Every title is compared first and only moves forward, so a transfer that
/// was cut short is continued by doing it again.
class ListTransfer extends Notifier<Transfer?> {
  static const _attempts = 6;

  /// Changes when a transfer begins or is stopped, so that an older one that is
  /// still waiting for something knows that it is over.
  Object? _current;

  @override
  Transfer? build() => null;

  // Files

  Future<ExportedList> export(Tracker tracker, MediaType type) async {
    final items = await _list(tracker, type);
    final shown = items.where((item) => !item.entry.isPrivate).toList();
    final titles = [
      for (final ListItem(:media, :entry) in shown)
        if (media.ids.mal case final mal?)
          (
            mal: mal,
            title: media.titles.romaji ?? media.titles.all.firstOrNull ?? '',
            entry: entry,
          ),
    ];
    return (
      file: ListFile(type, titles),
      private: items.length - shown.length,
      unknown: shown.length - titles.length,
    );
  }

  /// MyAnimeList hands out its files compressed.
  static ListFile read(List<int> bytes) {
    final packed = bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b;
    try {
      return ListFile.parse(
        utf8.decode(packed ? gzip.decode(bytes) : bytes, allowMalformed: true),
      );
    } on FormatException catch (error) {
      throw TrackerException('This file is damaged.', cause: error);
    }
  }

  Future<TransferPlan> planImport(ListFile file, Tracker target) async {
    final there = _byId(target, await _list(target, file.type));
    final known = {
      for (final media in await ref.read(catalogueProvider).byMalIds(
        file.type,
        [for (final title in file.titles) title.mal],
      ))
        ?media.ids.mal: media,
    };
    final wanted = <TransferItem>[];
    var unknown = 0;
    for (final (:mal, title: _, :entry) in file.titles) {
      final media = known[mal];
      final id = target.idOf(media?.ids ?? MediaIds(anilist: 0, mal: mal)) ?? 0;
      if (id == 0) {
        unknown++;
      } else {
        wanted.add(TransferItem(file.type, id, entry, there[id], media: media));
      }
    }
    return _plan(target, wanted, unknown: unknown);
  }

  // From one service to another

  Future<TransferPlan> planCopy(Tracker source, Tracker target) async {
    final wanted = <TransferItem>[];
    var private = 0;
    var unknown = 0;
    for (final type in MediaType.values) {
      final (from, to) = await (_list(source, type), _list(target, type)).wait;
      final there = _byId(target, to);
      for (final ListItem(:media, :entry) in from) {
        final id = target.idOf(media.ids);
        if (entry.isPrivate && !target.hasPrivateEntries) {
          private++;
        } else if (id == null) {
          unknown++;
        } else {
          wanted.add(TransferItem(type, id, entry, there[id], media: media));
        }
      }
    }
    return _plan(
      target,
      wanted,
      source: source,
      private: private,
      unknown: unknown,
    );
  }

  TransferPlan _plan(
    Tracker target,
    List<TransferItem> wanted, {
    Tracker? source,
    int private = 0,
    int unknown = 0,
  }) {
    final items = [
      for (final item in wanted)
        if (catchUp(item.from, item.to) != null) item,
    ];
    return TransferPlan(
      target,
      items,
      source: source,
      same: wanted.length - items.length,
      private: private,
      unknown: unknown,
    );
  }

  Future<List<ListItem>> _list(Tracker tracker, MediaType type) => ref
      .read(signInProvider(tracker.id).notifier)
      .withToken((s) => tracker.list(s.token, s.account, type));

  static Map<int, ListEntry> _byId(Tracker tracker, List<ListItem> items) => {
    for (final item in items) ?tracker.idOf(item.media.ids): item.entry,
  };

  // Sending

  /// Returns when everything was sent or it ended early.
  Future<void> run(TransferPlan plan) async {
    if (state?.running ?? false) return;
    final mine = _current = Object();
    bool over() => !ref.mounted || _current != mine;
    state = Transfer(plan.target, total: plan.items.length);
    final pause = ref.read(transferPauseProvider);
    String? problem;
    for (final item in plan.items) {
      final taken = Stopwatch()..start();
      try {
        await _sendPatiently(plan, item, pause, over);
      } on TrackerException catch (error) {
        debugPrint('Not sent to ${plan.target.name}: $error');
        if (over()) return;
        if (error.temporary || error.signedOut) {
          problem = error.message;
          break;
        }
        state = state!.copyWith(failed: state!.failed + 1);
      }
      if (over()) return;
      state = state!.copyWith(done: state!.done + 1);
      if (state!.done == state!.total) break;
      final left = plan.target.pace - taken.elapsed;
      if (left > Duration.zero) await pause(left);
      if (over()) return;
    }
    _end(problem);
  }

  void stop() => _end('You stopped it. Do it again to go on.');

  void _end(String? problem) {
    final ended = state;
    if (ended == null) return;
    _current = null;
    state = ended.copyWith(running: false, problem: problem);
    if (ref.read(mainTrackerProvider).id == ended.target.id) {
      MediaType.values.map(myListProvider.call).forEach(ref.invalidate);
    }
  }

  void dismiss() {
    if (!(state?.running ?? false)) state = null;
  }

  Future<void> _sendPatiently(
    TransferPlan plan,
    TransferItem item,
    Future<void> Function(Duration) pause,
    bool Function() over,
  ) async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await _send(plan, item);
      } on TrackerException catch (error) {
        if (!error.temporary || attempt == _attempts) rethrow;
      }
      // A service that is busy usually wants a minute.
      await pause(Duration(seconds: 15 * attempt));
      if (over()) return;
    }
  }

  Future<void> _send(TransferPlan plan, TransferItem item) => ref
      .read(signInProvider(plan.target.id).notifier)
      .withToken((signIn) async {
        final target = plan.target;
        // This can take a while, and the person may go on watching.
        final from = _shown(plan.source, item) ?? item.from;
        final to = target.listHasGaps
            ? (await target.state(signIn.token, item.type, item.id)).entry
            : _shown(target, item) ?? item.to;
        final change = catchUp(from, to);
        if (change != null) {
          await target.save(signIn.token, item.type, item.id, change);
        }
      });

  /// The title on the list that the app shows, if that is [tracker]'s.
  ListEntry? _shown(Tracker? tracker, TransferItem item) {
    final id = item.media?.ids.anilist;
    if (id == null || ref.read(mainTrackerProvider).id != tracker?.id) {
      return null;
    }
    return ref.read(listEntryProvider((type: item.type, id: id)));
  }
}
