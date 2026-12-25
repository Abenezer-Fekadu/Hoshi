import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_api/tracker_api.dart';

import 'accounts.dart';
import 'progress_sync.dart';

const signInScheme = 'hoshi';

/// Where the browser goes once somebody has said yes at [tracker]. It has to
/// be the redirect URL of the client whose ID the app uses.
Uri signInAddress(Tracker tracker) =>
    Uri(scheme: signInScheme, host: tracker.id);

/// Whether the system hands [signInAddress] to the app. Elsewhere people copy
/// a code from the browser.
final canReturnFromBrowser = Platform.isAndroid || Platform.isIOS;

/// How it goes after coming back from the browser. An error is a
/// [TrackerException].
final signInReturnProvider = NotifierProvider<SignInReturn, AsyncValue<void>>(
  SignInReturn.new,
);

/// A sign-in on its way through the browser.
typedef _Asked = ({String trackerId, String secret});

class SignInReturn extends Notifier<AsyncValue<void>> {
  static const _patience = Duration(minutes: 20);
  static const _key = 'signIn.asked';

  @override
  AsyncValue<void> build() => const AsyncData(null);

  SecretStore get _store => ref.read(secretStoreProvider);

  /// The page to send the person to.
  ///
  /// This is stored, because the app can be closed while the browser is open.
  Future<Uri> begin(Tracker tracker) async {
    state = const AsyncData(null);
    final secret = newSignInSecret();
    try {
      await _store.write(
        _key,
        jsonEncode({
          'tracker': tracker.id,
          'at': DateTime.now().toIso8601String(),
          'secret': secret,
        }),
      );
    } on Object catch (error) {
      throw TrackerException(
        'This device did not let Hoshi store the sign-in safely.',
        cause: error,
      );
    }
    return tracker.signInUrl(ref.read(clientIdProvider(tracker.id)), secret);
  }

  /// Links that come without having been asked for are ignored: any page can
  /// open one, and would sign people in to an account that is not theirs.
  Future<void> receive(Uri link) async {
    final asked = await _asked();
    if (asked == null || asked.trackerId != link.host) return;
    await _forget();

    final tracker = ref
        .read(trackersProvider)
        .firstWhere((t) => t.id == asked.trackerId);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      if (!link.queryParameters.containsKey('code') &&
          !link.fragment.contains('access_token=')) {
        throw TrackerException(
          '${tracker.name} did not let Hoshi in. You can try again.',
        );
      }
      await _finish(tracker, '$link', asked.secret);
    });
  }

  /// For what the person copied from the browser themselves.
  Future<void> bring(Tracker tracker, String answer) async {
    final asked = await _asked();
    await _finish(
      tracker,
      answer,
      asked?.trackerId == tracker.id ? asked!.secret : '',
    );
    await _forget();
  }

  Future<void> _finish(Tracker tracker, String answer, String secret) async {
    await ref
        .read(signInProvider(tracker.id).notifier)
        .signIn(answer, secret: secret);
    ref.read(progressSyncProvider).send().ignore();
  }

  Future<_Asked?> _asked() async {
    try {
      final saved = await _store.read(_key);
      if (saved == null) return null;
      final json = jsonDecode(saved) as Map;
      final at = DateTime.parse(json['at'] as String);
      if (DateTime.now().difference(at) > _patience) {
        await _forget();
        return null;
      }
      return (
        trackerId: json['tracker'] as String,
        secret: json['secret'] as String,
      );
    } on Object catch (error) {
      debugPrint('The sign-in that was asked for could not be read: $error');
      return null;
    }
  }

  Future<void> _forget() async {
    try {
      await _store.write(_key, null);
    } on Object catch (error) {
      debugPrint('The sign-in that was asked for stays: $error');
    }
  }
}
