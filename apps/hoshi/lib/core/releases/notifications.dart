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

  /// Tells what the trackers announced.
  Future<void> showNotices(List<StoredNotice> notices);

  /// Shows how far downloads are, in one notification that stays. Null takes
  /// it away.
  Future<void> showDownload(DownloadStatus? status);

  Future<void> showDownloadsEnded(int done, int failed, String names);

  /// Takes back what was shown about episodes, chapters and announcements:
  /// all of it, or only about [units] and [notices].
  Future<void> clear({
    Iterable<NewUnit>? units,
    Iterable<StoredNotice>? notices,
  });

  /// Takes back that downloads have ended.
  Future<void> clearDownloadsEnded();
}

class DownloadStatus {
  const DownloadStatus({
    required this.title,
    required this.text,
    this.progress,
  });

  final String title;
  final String text;

  /// From 0 to 1, or null while that is not known.
  final double? progress;
}

final notificationsProvider = Provider<Notifications>(
  (ref) => SystemNotifications(),
);

class SystemNotifications implements Notifications {
  /// More than this become one.
  static const _single = 6;
  static const _summary = 0;
  static const _downloading = -1;
  static const _downloaded = -2;
  static const _announced = -3;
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

  // Below the ones that have a place of their own.
  static int _idOf(StoredNotice notice) =>
      -10 - notice.id.hashCode.abs() % 100000000;

  @override
  Future<void> showNotices(List<StoredNotice> notices) async {
    if (notices.isEmpty) return;
    await _start();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'announcements',
        'Announcements',
        styleInformation: BigTextStyleInformation(''),
      ),
    );
    if (notices.length > _single ~/ 2) {
      await _plugin.show(
        id: _announced,
        title: '${notices.length} announcements',
        body: notices.map((notice) => notice.title).join('\n'),
        notificationDetails: details,
        payload: noticesPayload,
      );
      return;
    }
    for (final notice in notices) {
      await _plugin.show(
        id: _idOf(notice),
        title: notice.title,
        body: notice.body,
        notificationDetails: details,
        payload: notice.mediaId == null
            ? noticesPayload
            : 'media|${notice.mediaType!.name}|${notice.mediaId}',
      );
    }
  }

  @override
  Future<void> showDownload(DownloadStatus? status) async {
    await _start();
    if (status == null) return _plugin.cancel(id: _downloading);
    final progress = status.progress;
    await _plugin.show(
      id: _downloading,
      title: status.title,
      body: progress == null
          ? status.text
          : '${status.text}, ${(progress * 100).round()} %',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'downloading',
          'Downloads in progress',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          showWhen: false,
          showProgress: true,
          maxProgress: 100,
          progress: ((progress ?? 0) * 100).round(),
          indeterminate: progress == null,
        ),
      ),
      payload: downloadsPayload,
    );
  }

  @override
  Future<void> showDownloadsEnded(int done, int failed, String names) async {
    await _start();
    String count(int n) => '$n download${n == 1 ? '' : 's'}';
    await _plugin.show(
      id: _downloaded,
      title: [
        if (done > 0) '${count(done)} finished',
        if (failed > 0) done > 0 ? '$failed failed' : '${count(failed)} failed',
      ].join(', '),
      body: names,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'downloads',
          'Finished downloads',
          styleInformation: BigTextStyleInformation(''),
        ),
      ),
      payload: downloadsPayload,
    );
  }

  /// Linux cannot do this for notifications of an earlier run.
  static final _canTakeBack = Platform.isAndroid || Platform.isIOS;

  @override
  Future<void> clear({
    Iterable<NewUnit>? units,
    Iterable<StoredNotice>? notices,
  }) async {
    if (!_canTakeBack) return;
    await _start();
    final shown = {
      for (final one in await _plugin.getActiveNotifications())
        ?one.id: one.groupKey,
    };
    final some = {
      for (final unit in units ?? const <NewUnit>[]) unit.id,
      for (final notice in notices ?? const <StoredNotice>[]) _idOf(notice),
    };
    final all = units == null && notices == null;
    for (final id in shown.keys) {
      // What is being downloaded goes on whether it was seen or not.
      if (id == _downloading || id == _downloaded) continue;
      if (all || some.contains(id)) await _plugin.cancel(id: id);
    }
    // Android leaves the head of a group when nothing is below it any more.
    if (!all &&
        (shown[_summary]?.contains(_group) ?? false) &&
        shown.keys.every((id) => id <= _summary || some.contains(id))) {
      await _plugin.cancel(id: _summary);
    }
  }

  @override
  Future<void> clearDownloadsEnded() async {
    if (!_canTakeBack) return;
    await _start();
    await _plugin.cancel(id: _downloaded);
  }
}

/// Leads to everything that is new.
const newPayload = 'new';

/// Leads to what the trackers announced.
const noticesPayload = 'notices';

const downloadsPayload = 'downloads';

/// Leads to one title: `media|anime|12` or `title|manga|source|entry`.
String payloadOf(NewUnit unit) => unit.sourceId == catalogueId
    ? 'media|${unit.type.name}|${unit.entryId}'
    : [
        'title',
        unit.type.name,
        Uri.encodeComponent(unit.sourceId),
        Uri.encodeComponent(unit.entryId),
      ].join('|');
