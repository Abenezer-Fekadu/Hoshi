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
  FakeTracker({this.id = 'fake', this.hasPrivateEntries = true});

  final progress = <int, int>{};
  List<ListItem> items = const [];
  TrackerException? failure;
  var saves = 0;
  var removals = 0;
  var isPrivate = false;
  final tokens = <String>{};
  ListChange? lastChange;

  void _check() {
    if (failure != null) throw failure!;
  }

  @override
  final String id;

  @override
  final bool hasPrivateEntries;

  @override
  Duration get pace => Duration.zero;

  @override
  bool listHasGaps = false;

  @override
  String get name => 'Fake';

  @override
  int get scoreSteps => 20;

  @override
  bool isClientId(String text) => true;

  @override
  Uri signInUrl(String clientId, String secret) =>
      Uri.parse('https://example.com');

  /// The next sign-ins, instead of ones that never end.
  final credentials = <Credentials>[];
  var renewals = 0;

  @override
  Future<Credentials> signIn(
    String clientId,
    String answer,
    String secret,
  ) async =>
      credentials.isEmpty ? Credentials(answer) : credentials.removeAt(0);

  @override
  Future<Credentials> renew(String clientId, Credentials old) async {
    renewals++;
    if (credentials.isEmpty) throw signInEnded(this);
    return credentials.removeAt(0);
  }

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
  Future<TrackedState> state(String token, MediaType type, int mediaId) async {
    _check();
    tokens.add(token);
    final known = progress[mediaId];
    return (
      entry: known == null
          ? null
          : ListEntry(
              id: 1,
              status: ListStatus.current,
              progress: known,
              isPrivate: isPrivate,
            ),
      unitCount: 12,
    );
  }

  @override
  Future<ListEntry> save(
    String token,
    MediaType type,
    int mediaId,
    ListChange change,
  ) async {
    _check();
    saves++;
    lastChange = change;
    if (change.progress != null) progress[mediaId] = change.progress!;
    return ListEntry(
      id: 1,
      status: change.status ?? ListStatus.current,
      progress: progress[mediaId] ?? 0,
      isPrivate: isPrivate,
    );
  }

  @override
  Future<void> remove(String token, MediaType type, int entryId) async {
    _check();
    progress.clear();
    removals++;
  }
}

/// One that keeps favourites as well.
class FakeKeeper extends FakeTracker implements FavouriteKeeper {
  final loved = <(FavouriteKind, int)>[];
  final asked = <String>[];

  @override
  Future<List<Favourite>> favourites(String token) async {
    _check();
    return [
      for (final (kind, id) in loved)
        Favourite(kind: kind, id: id, name: 'There $id'),
    ];
  }

  @override
  Future<void> setFavourite(
    String token,
    FavouriteKind kind,
    int id, {
    required bool isFavourite,
  }) async {
    _check();
    asked.add('${isFavourite ? '+' : '-'}$id');
    isFavourite ? loved.insert(0, (kind, id)) : loved.remove((kind, id));
  }
}
