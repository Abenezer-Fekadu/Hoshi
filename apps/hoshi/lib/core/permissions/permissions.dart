import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the system can allow Hoshi, and lets apps ask about.
enum Permission {
  /// New episodes and chapters, and how far downloads are.
  notifications,

  /// Looking for new episodes on time, although the app was not used lately.
  background,

  /// Opening the installer with a new version.
  install,

  /// Opening links to AniList and MyAnimeList without asking.
  links,

  /// Keeping downloads in any folder. Those that every app may use need none.
  files,
}

/// Null where the system has no such thing.
typedef Permissions = Map<Permission, bool>;

abstract interface class PermissionDesk {
  Future<Permissions> look();

  /// Opens the page of the system where it can be changed.
  Future<void> open(Permission permission);

  /// Everything the system has about this app.
  Future<void> openAll();
}

/// Only Android has pages that an app can lead to one by one.
final hasPermissionPages = Platform.isAndroid;

final permissionDeskProvider = Provider<PermissionDesk>(
  (ref) => const _SystemDesk(),
);

final permissionsProvider = FutureProvider.autoDispose<Permissions>(
  (ref) => ref.watch(permissionDeskProvider).look(),
);

/// The other side is `Permissions.kt`.
class _SystemDesk implements PermissionDesk {
  const _SystemDesk();

  static const _channel = MethodChannel('hoshi/permissions');

  @override
  Future<Permissions> look() async {
    if (!hasPermissionPages) return const {};
    final found = await _channel.invokeMapMethod<String, bool>('look');
    return {
      for (final permission in Permission.values)
        permission: ?found?[permission.name],
    };
  }

  @override
  Future<void> open(Permission permission) =>
      _channel.invokeMethod('open', permission.name);

  @override
  Future<void> openAll() => _channel.invokeMethod('open', 'all');
}
