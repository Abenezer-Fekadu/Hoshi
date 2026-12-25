import 'package:source_api/source_api.dart' show MediaType, RemoteFile;

import 'exceptions.dart';
import 'media.dart';

class Account {
  const Account({required this.id, required this.name, this.avatar});

  final int id;
  final String name;
  final RemoteFile? avatar;
}

/// What lets the app use somebody's account.
class Credentials {
  const Credentials(this.token, {this.refreshToken, this.expiresAt});

  /// Sent with each request.
  final String token;

  /// Gets a new [token] without asking the person again, at services that
  /// have this.
  final String? refreshToken;
  final DateTime? expiresAt;

  bool isOver(DateTime now) => expiresAt != null && !now.isBefore(expiresAt!);
}

/// What a tracker knows about one title and the person's place in it.
typedef TrackedState = ({ListEntry? entry, int? unitCount});

/// Keeps a person's list. Every method throws [TrackerException] on failure,
/// and nothing else.
///
/// The token from signing in is passed to each call, so that a tracker holds
/// no secrets and no state.
///
/// Numbers of titles always come with a [MediaType]: some services count anime
/// and manga separately, so that both have a number 1.
abstract interface class Tracker {
  /// Never changes: it is stored next to the sign-in, and it is where the
  /// browser returns to (`hoshi://<id>`).
  String get id;
  String get name;

  /// How many scores there are above "none".
  int get scoreSteps;

  /// Whether a title can be hidden from everybody else.
  bool get hasPrivateEntries;

  /// How long to wait between two requests when there are many to send, so that
  /// the service does not turn the app away.
  Duration get pace;

  /// Whether [text] looks like the ID this service gives to an app.
  bool isClientId(String text);

  /// The page on which the person allows the app to use their account.
  ///
  /// [secret] is made up by the app for this one sign-in. A service that
  /// supports it only lets in whoever knows it.
  Uri signInUrl(String clientId, String secret);

  /// Finishes signing in. [answer] is the address the browser was sent to
  /// afterwards, or the code the person copied from there.
  Future<Credentials> signIn(String clientId, String answer, String secret);

  /// New credentials for ones that have a [Credentials.refreshToken].
  Future<Credentials> renew(String clientId, Credentials old);

  /// This service's number for a title, or null if it does not have it.
  int? idOf(MediaIds ids);

  Future<Account> account(String token);

  /// Whether [list] leaves out titles that the catalogue does not have. If so,
  /// only [state] says for certain that a title is not on it.
  bool get listHasGaps;

  Future<List<ListItem>> list(String token, Account account, MediaType type);

  Future<TrackedState> state(String token, MediaType type, int mediaId);

  /// Adds the title when it is not on the list yet.
  Future<ListEntry> save(
    String token,
    MediaType type,
    int mediaId,
    ListChange change,
  );

  /// [entryId] is [ListEntry.id].
  Future<void> remove(String token, MediaType type, int entryId);
}

/// For services whose sign-in simply lasts until it ends.
TrackerException signInEnded(Tracker tracker) => TrackerException(
  'Your ${tracker.name} sign-in has ended. Sign in again.',
  signedOut: true,
);
