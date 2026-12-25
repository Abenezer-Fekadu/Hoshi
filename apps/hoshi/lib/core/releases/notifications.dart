import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../database/database.dart';

/// Shows notifications of the system. Replaced in tests.
abstract interface class Notifications {
  /// Asks for permission where that is needed. False when it was refused.
  Future<bool> ask();

  /// Tells about new episodes and chapters.
  Future<void> show(List<NewUnit> units);

  /// Takes back what was shown.
  Future<void> clear();
}

final notificationsProvider = Provider<Notifications>(
  (ref) => SystemNotifications(),
);

class SystemNotifications implements Notifications {
  /// More than this become one.
  static const _single = 6;
  static const _summary = 0;
  static const _group = 'dev.hoshi.hoshi.new';

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  /// [onOpen] gets what a notification leads to, also the one that started the
  /// app.
  Future<void> open(ValueChanged<String> onOpen) async {
    try {
      await _start(onOpen);
      if (Platform.isLinux) return; // It cannot tell what started the app.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final payload = launch?.notificationResponse?.payload;
      if ((launch?.didNotificationLaunchApp ?? false) && payload != null) {
        onOpen(payload);
      }
    } on Object catch (error) {
      debugPrint('Notifications do not work here: $error');
    }
  }

  Future<void> _start([ValueChanged<String>? onOpen]) =>
      _ready ??= _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: _darwin,
          macOS: _darwin,
          linux: LinuxInitializationSettings(defaultActionName: 'Open'),
          windows: WindowsInitializationSettings(
            appName: 'Hoshi',
            appUserModelId: 'dev.hoshi.hoshi',
            guid: '7c7ed8a0-2c0b-4d55-8c6b-0d6b2f3f9a51',
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          if (response.payload case final payload?) onOpen?.call(payload);
        },
      );

  /// Asks only once the person wants notifications.
  static const _darwin = DarwinInitializationSettings(
    requestAlertPermission: false,
    requestBadgePermission: false,
    requestSoundPermission: false,
  );

  @override
  Future<bool> ask() async {
    await _start();
    final allowed = switch (defaultTargetPlatform) {
      TargetPlatform.android =>
        await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission(),
      TargetPlatform.iOS =>
        await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, sound: true),
      TargetPlatform.macOS =>
        await _plugin
            .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, sound: true),
      _ => true,
    };
    return allowed ?? true;
  }

  @override
  Future<void> show(List<NewUnit> units) async {
    if (units.isEmpty) return;
    await _start();
    if (units.length > _single) {
      await _plugin.show(
        id: _summary,
        title: '${units.length} titles have something new',
        body: units.map((unit) => unit.name).join(', '),
        notificationDetails: _details(units.last.type),
        payload: newPayload,
      );
      return;
    }
    for (final unit in units) {
      await _plugin.show(
        id: unit.id,
        title: unit.name,
        body: '${unit.label} out now',
        notificationDetails: _details(unit.type, group: units.length > 1),
        payload: payloadOf(unit),
      );
    }
    if (units.length > 1 && Platform.isAndroid) {
      await _plugin.show(
        id: _summary,
        title: 'New in Hoshi',
        body: units.map((unit) => unit.name).join(', '),
        notificationDetails: _details(
          units.last.type,
          group: true,
          summary: true,
        ),
        payload: newPayload,
      );
    }
  }

  /// Each kind has a channel, so that Android can give it a sound of its own.
  static NotificationDetails _details(
    MediaType type, {
    bool group = false,
    bool summary = false,
  }) {
    final anime = type == MediaType.anime;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        anime ? 'episodes' : 'chapters',
        anime ? 'New episodes' : 'New chapters',
        groupKey: group ? _group : null,
        setAsGroupSummary: summary,
        groupAlertBehavior: GroupAlertBehavior.summary,
        styleInformation: const BigTextStyleInformation(''),
      ),
    );
  }

  @override
  Future<void> clear() async {
    // Linux cannot do this for notifications of an earlier run.
    if (_ready == null || !(Platform.isAndroid || Platform.isIOS)) return;
    await _plugin.cancelAll();
  }
}

/// Leads to everything that is new.
const newPayload = 'new';

/// Leads to one title: `media|anime|12` or `title|manga|source|entry`.
String payloadOf(NewUnit unit) => unit.sourceId == catalogueId
    ? 'media|${unit.type.name}|${unit.entryId}'
    : [
        'title',
        unit.type.name,
        Uri.encodeComponent(unit.sourceId),
        Uri.encodeComponent(unit.entryId),
      ].join('|');
