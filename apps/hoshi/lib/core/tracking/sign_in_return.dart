import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_api/tracker_api.dart';

import '../preferences/preferences.dart';
import 'accounts.dart';
import 'progress_sync.dart';

/// Where the browser goes once somebody has said yes at the tracker. It has to
/// be the redirect URL of the client whose ID the app uses.
final signInAddress = Uri.parse('hoshi://anilist');

/// Whether the system hands [signInAddress] to the app. Elsewhere people copy
/// a code from the browser.
final canReturnFromBrowser = Platform.isAndroid || Platform.isIOS;

/// How it goes after coming back from the browser. An error is a
/// [TrackerException].
final signInReturnProvider = NotifierProvider<SignInReturn, AsyncValue<void>>(
  SignInReturn.new,
);

class SignInReturn extends Notifier<AsyncValue<void>> {
  static const _patience = Duration(minutes: 20);

  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// Call this before sending the person to the browser. Links that come
  /// without having been asked for are ignored: any page can open one, and
  /// would sign them in to an account that is not theirs.
  Future<void> expect() async {
    state = const AsyncData(null);
    await ref
        .read(preferencesProvider.notifier)
        .set(Settings.signInAsked, '${DateTime.now().millisecondsSinceEpoch}');
  }

  Future<void> receive(Uri link) async {
    final asked = int.tryParse(
      ref.read(preferencesProvider).get(Settings.signInAsked),
    );
    if (asked == null) return;
    final age = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(asked),
    );
    await ref.read(preferencesProvider.notifier).set(Settings.signInAsked, '');
    if (age > _patience) return;

    final answer = Uri.splitQueryString(link.fragment);
    final tracker = ref.read(mainTrackerProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final token = answer['access_token'];
      if (token == null) {
        throw TrackerException(
          '${tracker.name} did not let Hoshi in. You can try again.',
        );
      }
      await ref.read(signInProvider(tracker.id).notifier).signIn(token);
      ref.read(progressSyncProvider).send().ignore();
    });
  }
}
