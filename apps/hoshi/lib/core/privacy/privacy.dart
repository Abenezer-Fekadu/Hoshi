import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// Asks who is holding the device, by fingerprint, face or screen lock.
abstract interface class DeviceAuth {
  /// Whether this device has any of these set up.
  Future<bool> get isAvailable;

  Future<bool> ask(String reason);
}

class LocalDeviceAuth implements DeviceAuth {
  LocalDeviceAuth();

  final _auth = LocalAuthentication();

  @override
  Future<bool> get isAvailable async {
    try {
      return await _auth.isDeviceSupported();
    } on Exception {
      return false; // Linux has no such thing.
    }
  }

  @override
  Future<bool> ask(String reason) async {
    try {
      // Not `persistAcrossBackgrounding`: older versions of Android ask for the
      // PIN on a page of their own, and it would ask again after each answer.
      return await _auth.authenticate(localizedReason: reason);
    } on LocalAuthException {
      return false;
    }
  }
}

final deviceAuthProvider = Provider<DeviceAuth>((ref) => LocalDeviceAuth());

/// Whether the app can keep its contents out of the list of open apps.
final bool canHideContent = Platform.isAndroid || Platform.isIOS;

/// Android leaves the app out of screenshots as well. On iPhones `LockGate`
/// covers the app instead.
Future<void> hideContent(bool hide) async {
  if (!Platform.isAndroid) return;
  await const MethodChannel('hoshi/privacy')
      .invokeMethod<void>('hideContent', hide);
}
