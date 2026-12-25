import 'dart:async';
import 'dart:convert';

import 'package:html/parser.dart' show parseFragment;
import 'package:http/http.dart' as http;
import 'package:source_api/source_api.dart' show RemoteFile;
import 'package:xml/xml.dart';

import '../exceptions.dart';
import '../notices.dart';

/// The news that MyAnimeList publishes for feed readers.
///
/// Its interface for apps has no notifications, so this is what there is. It
/// works without an account and is the same for everybody.
class MyAnimeListNews {
  MyAnimeListNews(this._client, {Uri? feed})
    : _feed = feed ?? Uri.parse('https://myanimelist.net/rss/news.xml');

  final http.Client _client;
  final Uri _feed;

  /// The newest first.
  Future<List<Notice>> latest() async {
    try {
      final response = await _client
          .get(_feed)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw FormatException('HTTP ${response.statusCode}');
      }
      return parseNews(utf8.decode(response.bodyBytes, allowMalformed: true));
    } on Exception catch (error) {
      throw TrackerException(
        'The news of MyAnimeList could not be read.',
        temporary: true,
        cause: error,
      );
    }
  }
}

List<Notice> parseNews(String xml) => [
  for (final item in XmlDocument.parse(xml).findAllElements('item'))
    if ((
          _text(item, 'guid') ?? _text(item, 'link'),
          _text(item, 'title'),
          readFeedDate(_text(item, 'pubDate') ?? ''),
        )
        case (final id?, final title?, final at?))
      Notice(
        id: 'mal:$id',
        kind: NoticeKind.news,
        at: at,
        title: title,
        text: _text(item, 'description') ?? '',
        picture: switch (_web(_text(item, 'thumbnail'))) {
          final url? => RemoteFile(url),
          _ => null,
        },
        link: _web(_text(item, 'link')),
      ),
];

/// Some of the texts are escaped twice.
String? _text(XmlElement item, String name) {
  final element = item.childElements
      .where((child) => child.name.local == name)
      .firstOrNull;
  if (element == null) return null;
  final text = (parseFragment(element.innerText).text ?? '').trim();
  return text.isEmpty ? null : text;
}

Uri? _web(String? text) {
  final uri = Uri.tryParse(text ?? '');
  return uri != null && uri.isScheme('https') ? uri : null;
}

const _months = [
  ...['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'],
  ...['Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
];

/// "Fri, 25 Dec 2026 07:30:34 -0800". Null for anything else.
DateTime? readFeedDate(String text) {
  final match = RegExp(
    r'(\d{1,2}) (\w{3}) (\d{4}) (\d\d):(\d\d)(?::(\d\d))? ?([+-]\d{4})?',
  ).firstMatch(text);
  if (match == null) return null;
  final month = _months.indexOf(match[2]!) + 1;
  if (month == 0) return null;
  int part(int index) => int.parse(match[index] ?? '0');
  final zone = match[7] ?? '+0000';
  final shift = Duration(
    hours: int.parse(zone.substring(1, 3)),
    minutes: int.parse(zone.substring(3)),
  );
  final there = DateTime.utc(
    part(3),
    month,
    part(1),
    part(4),
    part(5),
    part(6),
  );
  return (zone.startsWith('-') ? there.add(shift) : there.subtract(shift))
      .toLocal();
}
