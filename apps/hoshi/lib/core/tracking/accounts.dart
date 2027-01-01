import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:source_api/source_api.dart' show RemoteFile;
import 'package:tracker_api/tracker_api.dart';

import '../preferences/preferences.dart';
import '../providers.dart';
import 'device_list.dart';
import 'favourites.dart';
import 'linux_secrets.dart';
import 'progress_sync.dart';

/// Given when building the app: `--dart-define=ANILIST_CLIENT_ID=1234`. It
/// says which app is asking and is not a secret.
const _builtInClientIds = {
  'anilist': String.fromEnvironment('ANILIST_CLIENT_ID'),
  'myanimelist': String.fromEnvironment('MAL_CLIENT_ID'),
};

/// For trying the app against the practice site instead of the real services.
const _practiceUrl = String.fromEnvironment('ANILIST_URL');
const _practiceMalUrl = String.fromEnvironment('MAL_URL');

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

final myAnimeListProvider = Provider<MyAnimeList>((ref) {
  final client = ref.watch(httpClientProvider);
  final catalogue = ref.watch(anilistProvider);
  return _practiceMalUrl.isEmpty
      ? MyAnimeList(client, catalogue)
      : MyAnimeList(
          client,
          catalogue,
          api: Uri.parse('$_practiceMalUrl/v2'),
          signInPage: Uri.parse('$_practiceMalUrl/oauth2'),
        );
});

/// Every service the app can keep a list at. To add one, implement [Tracker]
/// and put it here.
final trackersProvider = Provider<List<Tracker>>(
  (ref) => [ref.watch(anilistProvider), ref.watch(myAnimeListProvider)],
);

/// The ones somebody is signed in to.
final connectedTrackersProvider = Provider<List<Tracker>>(
  (ref) => [
    for (final tracker in ref.watch(trackersProvider))
      if (ref.watch(signInProvider(tracker.id).select((s) => s.value != null)))
        tracker,
  ],
);

/// Everywhere a list can be, with and without an account.
final listKeepersProvider = Provider<List<Tracker>>(
  (ref) => [...ref.watch(trackersProvider), ref.watch(deviceListProvider)],
);

/// The one to connect first, for somebody without an account.
final offeredTrackerProvider = Provider<Tracker>(
  (ref) => ref.watch(trackersProvider).first,
);

/// The one whose lists are shown: the one the person chose, or else the first
/// they are signed in to. Others are kept up to date with it. Without an
/// account it is the list of this device.
final mainTrackerProvider = Provider<Tracker>((ref) {
  final all = ref.watch(trackersProvider);
  final chosen = ref.watch(
    preferencesProvider.select((p) => p.get(Settings.mainTracker)),
  );
  return [
            for (final tracker in all)
              if (tracker.id == chosen) tracker,
            ...all,
          ]
          // While it is not known yet who is signed in, assume that somebody is.
          .where(
            (tracker) => ref.watch(
              signInProvider(tracker.id)
                  .select((s) => s.value != null || !s.hasValue),
            ),
          )
          .firstOrNull ??
      ref.watch(deviceListProvider);
});

/// A tracker's ID for this app, or empty when there is none yet.
final clientIdProvider = Provider.family<String, String>((ref, trackerId) {
  final practice = trackerId == 'anilist' ? _practiceUrl : _practiceMalUrl;
  if (practice.isNotEmpty) return 'practice';
  final builtIn = _builtInClientIds[trackerId] ?? '';
  return builtIn.isNotEmpty
      ? builtIn
      : ref.watch(
          preferencesProvider.select(
            (p) => p.get(Settings.clientId(trackerId)),
          ),
        );
});

/// Made up for one sign-in, so that nobody else can finish it.
String newSignInSecret() {
  final random = Random.secure();
  return base64Url
      .encode([for (var i = 0; i < 64; i++) random.nextInt(256)])
      .replaceAll('=', '');
}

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

SecretStore newSecretStore() => Platform.isLinux
    ? LinuxSecretStore(
        keyring: const DeviceSecretStore(),
        folder: getApplicationSupportDirectory,
      )
    : const DeviceSecretStore();

final secretStoreProvider = Provider<SecretStore>((ref) => newSecretStore());

class SignIn {
  const SignIn(this.credentials, this.account);

  factory SignIn.fromJson(Map<String, Object?> json) {
    final avatar = json['avatar'] as String?;
    final expires = json['expires'] as String?;
    return SignIn(
      Credentials(
        json['token']! as String,
        refreshToken: json['refresh'] as String?,
        expiresAt: expires == null ? null : DateTime.parse(expires),
      ),
      Account(
        id: json['id']! as int,
        name: json['name']! as String,
        avatar: avatar == null ? null : RemoteFile(Uri.parse(avatar)),
      ),
    );
  }

  final Credentials credentials;
  final Account account;

  String get token => credentials.token;

  /// Kept together, so that the app knows who is signed in without asking.
  Map<String, Object?> toJson() => {
    'token': token,
    'refresh': credentials.refreshToken,
    'expires': credentials.expiresAt?.toIso8601String(),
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
    if (trackerId == DeviceList.trackerId) {
      return const SignIn(Credentials(''), Account(id: 0, name: ''));
    }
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

  /// [answer] is what the person brought back from the tracker's page, and
  /// [secret] what they were sent there with.
  Future<void> signIn(String answer, {String secret = ''}) async {
    final text = answer.trim();
    if (text.isEmpty) {
      throw const TrackerException('Paste the code first.');
    }
    final SignIn signIn;
    try {
      final credentials = await _tracker.signIn(
        ref.read(clientIdProvider(trackerId)),
        text,
        secret,
      );
      signIn = SignIn(credentials, await _tracker.account(credentials.token));
    } on TrackerException catch (error) {
      if (!error.signedOut) rethrow;
      throw TrackerException(
        'That code did not work. Copy all of it and try again.',
        cause: error,
      );
    }
    try {
      await _store(signIn);
    } on Object catch (error) {
      throw TrackerException(
        'This device did not let Hoshi store the sign-in safely.',
        cause: error,
      );
    }
    state = AsyncData(signIn);
  }

  Future<void> _store(SignIn signIn) =>
      ref.read(secretStoreProvider).write(_key, jsonEncode(signIn.toJson()));

  /// Also forgets what was still waiting to be sent: the next person to sign
  /// in may be somebody else.
  Future<void> signOut() async {
    state = const AsyncData(null);
    await ref.read(progressSyncProvider).forget(trackerId);
    await ref.read(favouriteSyncProvider).forget(trackerId);
    try {
      await ref.read(secretStoreProvider).write(_key, null);
    } on Object catch (error) {
      debugPrint('The sign-in could not be removed: $error');
    }
  }

  /// Runs [action] with the token, and signs out when it is refused.
  Future<T> withToken<T>(Future<T> Function(SignIn signIn) action) async {
    var signIn = await future;
    if (signIn == null) {
      throw const TrackerException('Sign in first.', signedOut: true);
    }
    try {
      if (signIn.credentials.isOver(DateTime.now())) {
        signIn = await _renewed(signIn);
      }
      try {
        return await action(signIn);
      } on TrackerException catch (error) {
        if (!error.signedOut || signIn.credentials.refreshToken == null) {
          rethrow;
        }
      }
      // It may have ended early. If a new one is refused too, that is that.
      signIn = await _renewed(signIn);
      return await action(signIn);
    } on TrackerException catch (error) {
      // What was waiting is kept, for when the same person returns.
      if (error.signedOut && state.value?.token == signIn!.token) {
        state = const AsyncData(null);
        await ref.read(secretStoreProvider).write(_key, null);
      }
      rethrow;
    }
  }

  Future<SignIn>? _renewing;

  /// A renewal works once, so requests at the same time have to share it.
  Future<SignIn> _renewed(SignIn old) async {
    final now = state.value;
    if (now != null && now.token != old.token) return now;
    return _renewing ??= _renew(old).whenComplete(() => _renewing = null);
  }

  Future<SignIn> _renew(SignIn old) async {
    final credentials = await _tracker.renew(
      ref.read(clientIdProvider(trackerId)),
      old.credentials,
    );
    final signIn = SignIn(credentials, old.account);
    // Unless the person signed out in the meantime.
    if (state.value?.token == old.token) {
      state = AsyncData(signIn);
      try {
        await _store(signIn);
      } on Object catch (error) {
        debugPrint('The renewed sign-in could not be stored: $error');
      }
    }
    return signIn;
  }
}
