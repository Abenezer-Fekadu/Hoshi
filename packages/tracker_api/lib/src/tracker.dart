import 'package:source_api/source_api.dart' show MediaType, RemoteFile;

import 'exceptions.dart';
import 'media.dart';

class Account {
  const Account({required this.id, required this.name, this.avatar});

  final int id;
  final String name;
  final RemoteFile? avatar;
}

/// What a tracker knows about one title and the person's place in it.
typedef TrackedState = ({ListEntry? entry, int? unitCount});

/// Keeps a person's list. Every method throws [TrackerException] on failure,
/// and nothing else.
///
/// The token from signing in is passed to each call, so that a tracker holds
/// no secrets and no state.
abstract interface class Tracker {
  /// Never changes: it is stored next to the sign-in.
  String get id;
  String get name;

  /// The page on which the person allows the app to use their account. It ends
  /// by showing a code for them to bring back.
  Uri signInUrl(String clientId);

  /// This service's number for a title, or null if it does not have it.
  int? idOf(MediaIds ids);

  Future<Account> account(String token);

  Future<List<ListItem>> list(String token, Account account, MediaType type);

  Future<TrackedState> state(String token, int mediaId);

  /// Adds the title when it is not on the list yet. What is null stays as it
  /// is.
  Future<ListEntry> save(
    String token,
    int mediaId, {
    ListStatus? status,
    int? progress,
    int? score,
  });

  Future<void> remove(String token, int entryId);
}
