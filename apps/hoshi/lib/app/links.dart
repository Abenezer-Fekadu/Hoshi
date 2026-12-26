import 'dart:io';

import 'package:flutter/services.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart' show PersonKind;

import 'router.dart';

/// Where in the app a page of AniList or MyAnimeList leads, or null when there
/// is no such place.
String? siteLink(Uri link) {
  if (link.host.replaceFirst('www.', '') == 'myanimelist.net') {
    return _malLink(link);
  }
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

/// MyAnimeList's numbers for characters and people are its own, and nothing
/// says who they are at AniList.
String? _malLink(Uri link) {
  final page =
      RegExp(r'^/(anime|manga)/(\d{1,9})(/|$)').firstMatch(link.path) ??
      // The form of older links, such as /anime.php?id=1.
      RegExp(r'^/(anime|manga)\.php/id=(\d{1,9})$')
          .firstMatch('${link.path}/id=${link.queryParameters['id']}');
  return page == null
      ? null
      : Routes.malMedia(MediaType.parse(page[1]!), int.parse(page[2]!));
}

/// Where a shortcut on the icon of the app leads; see `shortcuts.xml`. One that
/// needs more than a place gives null.
String? goLink(Uri link) => switch (link.path) {
  '/search' => Routes.search(),
  '/new' => Routes.news,
  '/downloads' => Routes.downloads,
  _ => null,
};

/// The same for what somebody typed or pasted.
String? pastedLink(String text) {
  final link = RegExp(r'^https?://\S+$').hasMatch(text.trim())
      ? Uri.tryParse(text.trim())
      : null;
  return link == null ? null : siteLink(link);
}

/// Whether the system lets people choose the app that opens a link.
final bool canOpenLinks = Platform.isAndroid;

Future<void> openLinkSettings() =>
    const MethodChannel('hoshi/links').invokeMethod<void>('openSettings');
