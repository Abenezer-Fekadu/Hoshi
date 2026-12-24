import 'dart:io';

import 'package:flutter/services.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart' show PersonKind;

import 'router.dart';

/// Where in the app a page of AniList leads, or null when there is no such
/// place.
String? siteLink(Uri link) {
  final page = RegExp(r'^/(anime|manga|character|staff)/(\d{1,9})(/|$)')
      .firstMatch(link.path);
  if (link.host != 'anilist.co' || page == null) return null;
  final id = int.parse(page[2]!);
  return switch (page[1]!) {
    'character' => Routes.personOf(PersonKind.character, id),
    'staff' => Routes.personOf(PersonKind.staff, id),
    final type => Routes.media(MediaType.parse(type), id),
  };
}

/// Whether the system lets people choose the app that opens a link.
final bool canOpenLinks = Platform.isAndroid;

Future<void> openLinkSettings() =>
    const MethodChannel('hoshi/links').invokeMethod<void>('openSettings');
