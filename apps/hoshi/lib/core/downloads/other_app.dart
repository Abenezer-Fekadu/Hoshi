import 'dart:io';

import 'package:flutter/services.dart';
import 'package:source_api/source_api.dart' show VideoStream;
import 'package:url_launcher/url_launcher.dart';

/// Another app that downloads episodes.
typedef DownloadApp = ({String id, String name});

/// Asks with which app each time.
const anyApp = 'ask';

const _channel = MethodChannel('hoshi/downloader');

/// The download managers on this device that Hoshi knows.
Future<List<DownloadApp>> downloadApps() async {
  if (!Platform.isAndroid) return const [(id: anyApp, name: 'Browser')];
  final found = await _channel.invokeMapMethod<String, String>('apps');
  return [
    for (final MapEntry(:key, :value) in (found ?? const {}).entries)
      (id: key, name: value),
    (id: anyApp, name: 'Ask each time'),
  ];
}

/// Hands an episode over. False when there is no such app.
Future<bool> sendToApp(
  String app,
  VideoStream stream, {
  required String name,
}) async {
  final file = stream.file;
  if (!Platform.isAndroid) {
    return launchUrl(file.url, mode: LaunchMode.externalApplication);
  }
  return await _channel.invokeMethod<bool>('send', {
        'url': '${file.url}',
        'app': app == anyApp ? null : app,
        'name': name,
        'headers': file.headers,
      }) ??
      false;
}
