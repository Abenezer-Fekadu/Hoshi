import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../tracking/accounts.dart' show SecretStore, secretStoreProvider;

final pinProvider = Provider<Pin>((ref) => Pin(ref.watch(secretStoreProvider)));

sealed class PinAnswer {
  const PinAnswer();
}

class PinRight extends PinAnswer {
  const PinRight();
}

class PinWrong extends PinAnswer {
  const PinWrong(this.left);

  /// Tries before a pause.
  final int left;
}

/// Too many wrong ones.
class PinPause extends PinAnswer {
  const PinPause(this.wait);

  final Duration wait;
}

/// The number that opens the app. Only something made from it is stored, in
/// the keychain or keystore, from which it cannot be read back.
class Pin {
  Pin(this._store, {this.rounds = 60000, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const _key = 'lock.pin';
  static const _tries = 5;
  static const shortest = 4;
  static const longest = 12;

  final SecretStore _store;

  /// Makes trying all of them slow.
  final int rounds;
  final DateTime Function() _now;

  /// Also false when it can no longer be read.
  Future<bool> get isSet async => await _read() != null;

  Future<void> set(String pin) async {
    final random = math.Random.secure();
    final salt = [for (var i = 0; i < 16; i++) random.nextInt(256)];
    await _store.write(
      _key,
      jsonEncode({
        'salt': base64Encode(salt),
        'rounds': rounds,
        'made': base64Encode(await compute(_make, (pin, salt, rounds))),
      }),
    );
  }

  Future<void> remove() => _store.write(_key, null);

  /// Null when nothing has to be waited for.
  Future<Duration?> get pause async => _pause(await _read());

  Duration? _pause(Map<String, Object?>? saved) {
    final until = DateTime.tryParse('${saved?['until']}');
    final wait = until?.difference(_now());
    return wait == null || wait <= Duration.zero ? null : wait;
  }

  Future<PinAnswer> check(String pin) async {
    final saved = await _read();
    if (saved == null) return const PinRight();
    if (_pause(saved) case final wait?) return PinPause(wait);
    final made = await compute(_make, (
      pin,
      base64Decode(saved['salt']! as String),
      saved['rounds']! as int,
    ));
    if (_same(made, base64Decode(saved['made']! as String))) {
      if (saved.containsKey('wrong')) {
        await _store.write(
          _key,
          jsonEncode(
            {...saved}
              ..remove('wrong')
              ..remove('until'),
          ),
        );
      }
      return const PinRight();
    }
    final wrong = (saved['wrong'] as int? ?? 0) + 1;
    // Half a minute, then twice as long each time.
    final wait = wrong < _tries
        ? null
        : Duration(seconds: 30 * (1 << math.min(wrong - _tries, 6)));
    await _store.write(
      _key,
      jsonEncode({
        ...saved,
        'wrong': wrong,
        'until': ?(wait == null ? null : _now().add(wait).toIso8601String()),
      }),
    );
    return wait == null ? PinWrong(_tries - wrong) : PinPause(wait);
  }

  Future<Map<String, Object?>?> _read() async {
    try {
      final text = await _store.read(_key);
      return text == null ? null : (jsonDecode(text) as Map).cast();
    } on Object catch (error) {
      debugPrint('The PIN could not be read: $error');
      return null;
    }
  }

  static bool _same(List<int> a, List<int> b) {
    var difference = a.length ^ b.length;
    for (var i = 0; i < math.min(a.length, b.length); i++) {
      difference |= a[i] ^ b[i];
    }
    return difference == 0;
  }
}

/// PBKDF2 with one block of HMAC-SHA256.
Uint8List _make((String, List<int>, int) of) {
  final (pin, salt, rounds) = of;
  final hmac = Hmac(sha256, utf8.encode(pin));
  var last = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final made = Uint8List.fromList(last);
  for (var round = 1; round < rounds; round++) {
    last = hmac.convert(last).bytes;
    for (var i = 0; i < made.length; i++) {
      made[i] ^= last[i];
    }
  }
  return made;
}
