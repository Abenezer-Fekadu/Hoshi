import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:source_api/source_api.dart' show RemoteFile;
import 'package:tracker_api/tracker_api.dart';

import '../preferences/preferences.dart';
import '../providers.dart';
import 'progress_sync.dart';

/// Given when building the app: `--dart-define=ANILIST_CLIENT_ID=1234`. It
/// says which app is asking and is not a secret.
const _builtInClientId = String.fromEnvironment('ANILIST_CLIENT_ID');

/// For trying the app against the practice site instead of the real AniList.
const _practiceUrl = String.fromEnvironment('ANILIST_URL');

final anilistProvider = Provider<AniList>((ref) {
  final client = ref.watch(httpClientProvider);
  return _practiceUrl.isEmpty
      ? AniList(client)
      : AniList(
          client,
          endpoint: Uri.parse(_practiceUrl),
          signInPage: Uri.parse('$_practiceUrl/authorize'),
        );
});

/// Every service the app can keep a list at. To add one, implement [Tracker]
/// and put it here.
final trackersProvider = Provider<List<Tracker>>(
  (ref) => [ref.watch(anilistProvider)],
);

/// The one whose lists are shown. Others are kept up to date with it.
final mainTrackerProvider = Provider<Tracker>(
  (ref) => ref.watch(trackersProvider).first,
);

/// AniList's number for this app, or empty when there is none yet.
final clientIdProvider = Provider<String>((ref) {
  if (_practiceUrl.isNotEmpty) return 'practice';
  return _builtInClientId.isNotEmpty
      ? _builtInClientId
      : ref.watch(
          preferencesProvider.select((p) => p.get(Settings.anilistClientId)),
        );
});

/// Where sign-ins are kept: the keychain or keystore of the device.
abstract interface class SecretStore {
  Future<String?> read(String key);

  /// Null removes the value.
  Future<void> write(String key, String? value);
}

class DeviceSecretStore implements SecretStore {
  const DeviceSecretStore();

  static const _storage = FlutterSecureStorage(
    // The other keychain only opens for signed builds.
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String? value) => value == null
      ? _storage.delete(key: key)
      : _storage.write(key: key, value: value);
}

final secretStoreProvider = Provider<SecretStore>(
  (ref) => const DeviceSecretStore(),
);

class SignIn {
  const SignIn(this.token, this.account);

  factory SignIn.fromJson(Map<String, Object?> json) {
    final avatar = json['avatar'] as String?;
    return SignIn(
      json['token']! as String,
      Account(
        id: json['id']! as int,
        name: json['name']! as String,
        avatar: avatar == null ? null : RemoteFile(Uri.parse(avatar)),
      ),
    );
  }

  final String token;
  final Account account;

  /// Kept together, so that the app knows who is signed in without asking.
  Map<String, Object?> toJson() => {
    'token': token,
    'id': account.id,
    'name': account.name,
    'avatar': account.avatar?.url.toString(),
  };
}

/// Who is signed in at a tracker, by its id. Null means nobody.
final signInProvider =
    AsyncNotifierProvider.family<SignInNotifier, SignIn?, String>(
      SignInNotifier.new,
    );

class SignInNotifier extends AsyncNotifier<SignIn?> {
  SignInNotifier(this.trackerId);

  final String trackerId;

  String get _key => 'signIn.$trackerId';

  Tracker get _tracker =>
      ref.read(trackersProvider).firstWhere((t) => t.id == trackerId);

  @override
  Future<SignIn?> build() async {
    try {
      final saved = await ref.watch(secretStoreProvider).read(_key);
      return saved == null
          ? null
          : SignIn.fromJson((jsonDecode(saved) as Map).cast());
    } on Object catch (error) {
      // An unreadable sign-in is as good as none; signing in replaces it.
      debugPrint('The sign-in could not be read: $error');
      return null;
    }
  }

  /// [code] is what the person brought back from the tracker's page.
  Future<void> signIn(String code) async {
    final token = code.trim();
    if (token.isEmpty) {
      throw const TrackerException('Paste the code first.');
    }
    final Account account;
    try {
      account = await _tracker.account(token);
    } on TrackerException catch (error) {
      if (!error.signedOut) rethrow;
      throw TrackerException(
        'That code did not work. Copy all of it and try again.',
        cause: error,
      );
    }
    final signIn = SignIn(token, account);
    try {
      await ref
          .read(secretStoreProvider)
          .write(_key, jsonEncode(signIn.toJson()));
    } on Object catch (error) {
      throw TrackerException(
        'This device did not let Hoshi store the sign-in safely.',
        cause: error,
      );
    }
    state = AsyncData(signIn);
  }

  /// Also forgets what was still waiting to be sent: the next person to sign
  /// in may be somebody else.
  Future<void> signOut() async {
    state = const AsyncData(null);
    await ref.read(progressSyncProvider).forget(trackerId);
    try {
      await ref.read(secretStoreProvider).write(_key, null);
    } on Object catch (error) {
      debugPrint('The sign-in could not be removed: $error');
    }
  }

  /// Runs [action] with the token, and signs out when it is refused.
  Future<T> withToken<T>(Future<T> Function(SignIn signIn) action) async {
    final signIn = await future;
    if (signIn == null) {
      throw const TrackerException('Sign in first.', signedOut: true);
    }
    try {
      return await action(signIn);
    } on TrackerException catch (error) {
      // What was waiting is kept, for when the same person returns.
      if (error.signedOut && state.value?.token == signIn.token) {
        state = const AsyncData(null);
        await ref.read(secretStoreProvider).write(_key, null);
      }
      rethrow;
    }
  }
}
