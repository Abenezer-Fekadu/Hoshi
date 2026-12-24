import 'dart:io';

import 'package:flutter/services.dart';
import 'package:source_api/source_api.dart' show MediaType;

import 'router.dart';

/// Where in the app a link from outside leads, or null when the location is
/// one of the app's own.
String? siteLink(Uri link) {
  if (!link.hasAuthority) return null;
  final page = RegExp(r'^/(anime|manga)/(\d{1,9})(/|$)').firstMatch(link.path);
  if (link.host != 'anilist.co' || page == null) return Routes.home;
  return Routes.media(MediaType.parse(page[1]), int.parse(page[2]!));
}

/// Whether the system lets people choose the app that opens a link.
final bool canOpenLinks = Platform.isAndroid;

Future<void> openLinkSettings() =>
    const MethodChannel('hoshi/links').invokeMethod<void>('openSettings');
