import 'package:hoshi/core/tracking/accounts.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

class MemorySecrets implements SecretStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async =>
      value == null ? values.remove(key) : values[key] = value;
}

/// Keeps progress by title number. Every call throws [failure] if it is set.
class FakeTracker implements Tracker {
  final progress = <int, int>{};
  List<ListItem> items = const [];
  TrackerException? failure;
  var saves = 0;
  ListChange? lastChange;

  void _check() {
    if (failure != null) throw failure!;
  }

  @override
  String get id => 'fake';

  @override
  String get name => 'Fake';

  @override
  Uri signInUrl(String clientId) => Uri.parse('https://example.com');

  @override
  int? idOf(MediaIds ids) => ids.anilist;

  @override
  Future<Account> account(String token) async =>
      const Account(id: 1, name: 'Tester');

  @override
  Future<List<ListItem>> list(
    String token,
    Account account,
    MediaType type,
  ) async {
    _check();
    return [
      for (final item in items)
        if (item.media.type == type) item,
    ];
  }

  @override
  Future<TrackedState> state(String token, int mediaId) async {
    _check();
    final known = progress[mediaId];
    return (
      entry: known == null
          ? null
          : ListEntry(id: 1, status: ListStatus.current, progress: known),
      unitCount: 12,
    );
  }

  @override
  Future<ListEntry> save(String token, int mediaId, ListChange change) async {
    _check();
    saves++;
    lastChange = change;
    if (change.progress != null) progress[mediaId] = change.progress!;
    return ListEntry(
      id: 1,
      status: change.status ?? ListStatus.current,
      progress: progress[mediaId] ?? 0,
    );
  }

  @override
  Future<void> remove(String token, int entryId) async => _check();
}
