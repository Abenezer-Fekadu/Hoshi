/// Finds the pages of a comic in an EPUB, which is an archive with a web page
/// for each page of the book.
library;

import 'package:source_api/source_api.dart' show SourceException;

/// The [pictures] of a book in reading order. [read] gives the text of a file
/// in it, or null if it is not there.
///
/// The names of the files say little about their order, so this follows the
/// book's own list. Empty when it has none that can be followed.
Future<List<String>> epubPages(
  Iterable<String> pictures,
  Future<String?> Function(String path) read,
) async {
  final known = {for (final path in pictures) path.toLowerCase(): path};
  final container = await read('META-INF/container.xml');
  final book = _tags(container ?? '', 'rootfile').firstOrNull?['full-path'];
  final list = book == null ? null : await read(book);
  if (list == null) return const [];

  final items = {
    for (final item in _tags(list, 'item'))
      if (item case {'id': final id, 'href': final href})
        id: (path: _below(book!, href), about: item),
  };
  final pages = <String>{};
  var letters = 0;
  for (final step in _tags(list, 'itemref')) {
    final path = items[step['idref']]?.path;
    if (path == null) continue;
    if (known[path.toLowerCase()] case final picture?) {
      pages.add(picture);
      continue;
    }
    final page = await read(path);
    if (page == null) continue;
    letters += _lettersIn(page);
    for (final tag in [..._tags(page, 'img'), ..._tags(page, 'image')]) {
      final link = tag['src'] ?? tag['xlink:href'] ?? tag['href'];
      if (link == null) continue;
      if (known[_below(path, link).toLowerCase()] case final picture?) {
        pages.add(picture);
      }
    }
  }
  // Pages of a comic are pictures, with a word or two next to them at most.
  if (letters > 2000 && letters > pages.length * 400) {
    throw const SourceException(
      'This EPUB is a book of text. Hoshi opens those made of pictures.',
    );
  }
  final mark = _tags(
    list,
    'meta',
  ).where((meta) => meta['name'] == 'cover').firstOrNull?['content'];
  final cover =
      items.values
          .where(
            (item) => (item.about['properties'] ?? '')
                .split(' ')
                .contains('cover-image'),
          )
          .firstOrNull ??
      items[mark];
  return [
    if (known[cover?.path.toLowerCase()] case final picture?
        when pages.isNotEmpty && !pages.contains(picture))
      picture,
    ...pages,
  ];
}

/// The attributes of each [name] in [text], whatever its namespace is called.
Iterable<Map<String, String>> _tags(String text, String name) =>
    RegExp(
          '<(?:[\\w-]+:)?$name\\s((?:"[^"]*"|\'[^\']*\'|[^>"\'])*)>',
          caseSensitive: false,
        )
        .allMatches(text)
        .map(
          (tag) => {
            for (final part in _attribute.allMatches(tag[1]!))
              part[1]!.toLowerCase(): _plain(part[2] ?? part[3]!),
          },
        );

final _attribute = RegExp('([\\w:-]+)\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\')');

String _plain(String text) => text
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&#39;', "'")
    .replaceAll('&amp;', '&');

/// Where [link] in the file at [path] leads to.
String _below(String path, String link) {
  final plain = link.split('#').first.split('?').first;
  String name;
  try {
    name = Uri.decodeComponent(plain);
  } on ArgumentError {
    name = plain;
  }
  final parts = name.startsWith('/')
      ? <String>[]
      : (path.split('/')..removeLast());
  for (final part in name.split('/')) {
    if (part == '..') {
      if (parts.isNotEmpty) parts.removeLast();
    } else if (part.isNotEmpty && part != '.') {
      parts.add(part);
    }
  }
  return parts.join('/');
}

int _lettersIn(String page) {
  final start = page.indexOf(RegExp('<body', caseSensitive: false));
  return page
      .substring(start < 0 ? 0 : start)
      .replaceAll(
        RegExp(
          r'<(style|script)\b.*?</\1>',
          dotAll: true,
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(RegExp('<[^>]*>'), '')
      .replaceAll(RegExp(r'\s+'), '')
      .length;
}
