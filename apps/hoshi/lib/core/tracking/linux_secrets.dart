import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'accounts.dart';

/// Keeps secrets in the keyring of the desktop, such as GNOME's or KDE's. Not
/// every Linux has one: then they go into a file that only this user can open.
class LinuxSecretStore implements SecretStore {
  LinuxSecretStore({
    required this.keyring,
    required this.folder,
    Future<bool> Function()? hasKeyring,
  }) : _hasKeyring = hasKeyring ?? isKeyringThere;

  final SecretStore keyring;

  /// Of the app, for the file.
  final Future<Directory> Function() folder;
  final Future<bool> Function() _hasKeyring;

  late final Future<bool> _useKeyring = _hasKeyring();
  Future<void> _last = Future.value();

  /// Asks for it, which starts it if need be. The keyring itself is asked in a
  /// way that stops the whole app, so it must not be when nobody will answer.
  static Future<bool> isKeyringThere() async {
    if (Platform.environment['DBUS_SESSION_BUS_ADDRESS'] == null &&
        Platform.environment['XDG_RUNTIME_DIR'] == null) {
      return false;
    }
    DBusClient? bus;
    try {
      const name = 'org.freedesktop.secrets';
      bus = DBusClient.session();
      const patience = Duration(seconds: 6);
      if (await bus.nameHasOwner(name).timeout(patience)) return true;
      final startable = await bus.listActivatableNames().timeout(patience);
      if (!startable.contains(name)) return false;
      await bus.startServiceByName(name).timeout(patience);
      return true;
    } on Object catch (error) {
      debugPrint('There is no keyring: $error');
      return false;
    } finally {
      bus?.close().ignore();
    }
  }

  @override
  Future<String?> read(String key) async {
    if (await _useKeyring) {
      final value = await keyring.read(key);
      if (value != null) return value;
    }
    return (await _load())[key];
  }

  @override
  Future<void> write(String key, String? value) async {
    final useKeyring = await _useKeyring;
    if (useKeyring) await keyring.write(key, value);
    await _inFile(key, useKeyring ? null : value);
  }

  Future<File> _file() async =>
      File(p.join((await folder()).path, 'private', 'secrets.json'));

  Future<Map<String, String>> _load() async {
    await _last;
    final file = await _file();
    if (!await file.exists()) return {};
    return (jsonDecode(await file.readAsString()) as Map).cast();
  }

  /// One change after the other, or they would undo each other.
  Future<void> _inFile(String key, String? value) {
    Future<void> change() async {
      final file = await _file();
      final all = await file.exists()
          ? (jsonDecode(await file.readAsString()) as Map)
                .cast<String, String>()
          : <String, String>{};
      if (all[key] == value) return;
      value == null ? all.remove(key) : all[key] = value;
      // The folder is closed to others before anything is put into it.
      await file.parent.create(recursive: true);
      final closed = await Process.run('chmod', ['700', file.parent.path]);
      if (closed.exitCode != 0) {
        throw FileSystemException('It is open to others', file.parent.path);
      }
      final next = File('${file.path}.new');
      await next.writeAsString(jsonEncode(all), flush: true);
      await next.rename(file.path);
    }

    final done = _last.then((_) => change());
    _last = done.catchError((_) {});
    return done;
  }
}
