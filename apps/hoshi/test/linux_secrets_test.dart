@TestOn('linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/linux_secrets.dart';

class _Keyring implements SecretStore {
  final values = <String, String>{};
  var asked = 0;

  @override
  Future<String?> read(String key) async {
    asked++;
    return values[key];
  }

  @override
  Future<void> write(String key, String? value) async {
    asked++;
    value == null ? values.remove(key) : values[key] = value;
  }
}

void main() {
  late Directory folder;
  late _Keyring keyring;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('hoshi-secrets');
    keyring = _Keyring();
    addTearDown(() => folder.delete(recursive: true));
  });

  LinuxSecretStore store({required bool hasKeyring}) => LinuxSecretStore(
    keyring: keyring,
    folder: () async => folder,
    hasKeyring: () async => hasKeyring,
  );

  test('uses the keyring and leaves no file', () async {
    final secrets = store(hasKeyring: true);
    await secrets.write('a', 'one');
    expect(await secrets.read('a'), 'one');
    expect(keyring.values, {'a': 'one'});
    expect(folder.listSync(), isEmpty);
  });

  test('without a keyring, never asks it and uses a private file', () async {
    final secrets = store(hasKeyring: false);
    await Future.wait([secrets.write('a', 'one'), secrets.write('b', 'two')]);
    expect(await secrets.read('a'), 'one');
    expect(await store(hasKeyring: false).read('b'), 'two');
    expect(keyring.asked, 0);
    final place = Directory('${folder.path}/private');
    expect(place.statSync().modeString(), 'rwx------');

    await secrets.write('a', null);
    expect(await secrets.read('a'), isNull);
    expect(await secrets.read('b'), 'two');
  });

  test('moves to a keyring that came later', () async {
    await store(hasKeyring: false).write('a', 'one');
    final secrets = store(hasKeyring: true);
    expect(await secrets.read('a'), 'one');
    await secrets.write('a', 'new');
    expect(keyring.values, {'a': 'new'});
    expect(await store(hasKeyring: false).read('a'), isNull);
  });
}
