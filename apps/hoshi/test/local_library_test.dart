import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/local/arriving_files.dart';
import 'package:hoshi/core/local/epub.dart';
import 'package:hoshi/core/local/folders.dart';
import 'package:hoshi/core/local/local_library.dart';
import 'package:hoshi/core/local/local_source.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:koni_archive/io.dart';
import 'package:source_api/source_api.dart';

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

/// Chooses the next folder without a dialog.
class _Folders extends PathFolders {
  _Folders(this.next);

  String next;

  @override
  Future<String?> pick() async => next;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late Directory manga;
  late AppDatabase database;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('hoshi_files');
    manga = await Directory('${temp.path}/My Manga').create();
    database = AppDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await database.close();
      await temp.delete(recursive: true);
    });
  });

  ProviderContainer open() {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(database),
        foldersProvider.overrideWithValue(_Folders(manga.path)),
        localFoldersProvider.overrideWithValue((
          kept: () async => Directory('${temp.path}/kept'),
          passing: () async => Directory('${temp.path}/passing'),
        )),
      ],
    );
    addTearDown(container.dispose);
    container.listen(localLibraryProvider, (_, _) {});
    return container;
  }

  Future<void> pack(String path, ArchiveWriteFormat format, int pages) async {
    final file = File('${manga.path}/$path');
    await file.parent.create(recursive: true);
    final writer = await createArchiveFile(file.path, format: format);
    await writer.addBytes(ArchiveEntrySpec(path: 'info.txt'), utf8.encode('x'));
    for (var i = pages; i > 0; i--) {
      await writer.addBytes(ArchiveEntrySpec(path: 'p/$i.png'), _pixel);
    }
    await writer.close();
  }

  Future<int> arrive(List<RemoteFile> pages) async {
    for (final page in pages) {
      final path = page.url.toFilePath();
      // What the reader does, without needing a screen.
      final stream = ArrivingImage(path).resolve(ImageConfiguration.empty);
      stream.addListener(ImageStreamListener((_, _) {}, onError: (_, _) {}));
      while (!await File(path).exists()) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }
    return pages.length;
  }

  test('reads an EPUB in the order of the book', () async {
    Future<void> book(String path, Map<String, String> files) async {
      final file = File('${manga.path}/$path');
      await file.parent.create(recursive: true);
      final writer = await createArchiveFile(
        file.path,
        format: const ZipWriteFormat(),
      );
      for (final MapEntry(key: path, value: text) in files.entries) {
        await writer.addBytes(
          ArchiveEntrySpec(path: path),
          path.endsWith('.png') ? _pixel : utf8.encode(text),
        );
      }
      await writer.close();
    }

    const container =
        '<container><rootfiles><rootfile media-type="x" '
        'full-path="OEBPS/book.opf"/></rootfiles></container>';
    await book('A/A c1.epub', {
      'mimetype': 'application/epub+zip',
      'META-INF/container.xml': container,
      'OEBPS/book.opf': '''
<opf:package><opf:manifest>
<opf:item id="a" href="text/a.xhtml"/><opf:item href='text/b%20b.xhtml' id='b'/>
<opf:item id="c" href="img/cover.png" properties="cover-image"/>
</opf:manifest><opf:spine><opf:itemref idref="b"/><opf:itemref idref="a"/>
</opf:spine></opf:package>''',
      'OEBPS/text/a.xhtml':
          '<body><img alt="1 > 0" src="../img/1.png"/></body>',
      'OEBPS/text/b b.xhtml':
          '<body><svg><image xlink:href="../img/2.png"/></svg></body>',
      'OEBPS/img/1.png': '',
      'OEBPS/img/2.png': '',
      'OEBPS/img/cover.png': '',
      'OEBPS/img/unused.png': '',
    });
    await book('A/A c2.epub', {
      'META-INF/container.xml': container,
      'OEBPS/book.opf': '<item id="a" href="a.xhtml"/><itemref idref="a"/>',
      'OEBPS/a.xhtml': '<body>${'Words. ' * 900}<img src="1.png"/></body>',
      'OEBPS/1.png': '',
    });
    expect(
      await epubPages(
        ['OEBPS/img/1.png', 'OEBPS/img/2.png', 'OEBPS/img/cover.png'],
        (path) async => {
          'META-INF/container.xml': container,
          'OEBPS/book.opf':
              '<item id="a" href="a.html"/><item id="b" href="img/2.png"/>'
              '<itemref idref="b"/><itemref idref="a"/>'
              '<item id="z" href="img/cover.png"/>'
              '<meta name="cover" content="z"/>',
          'OEBPS/a.html': '<IMG SRC="img/1.png">',
        }[path],
      ),
      ['OEBPS/img/cover.png', 'OEBPS/img/2.png', 'OEBPS/img/1.png'],
    );
    expect(await epubPages(['1.png'], (_) async => null), isEmpty);

    final hoshi = open();
    await hoshi.read(localLibraryProvider.future);
    await hoshi.read(localLibraryProvider.notifier).addFolder();
    final source = await hoshi.read(sourceProvider(localSourceId).future);
    final entry = (await source.search('a', MediaType.manga, 1)).entries.single;
    final units = (await source.details(entry.id, MediaType.manga)).units;
    expect(await arrive(await source.pages(units[0].id)), 3);
    await expectLater(
      source.pages(units[1].id),
      throwsA(
        isA<SourceException>().having(
          (e) => e.message,
          'message',
          contains('book of text'),
        ),
      ),
    );
  });

  test('finds, opens and forgets files', () async {
    await pack('A/A c1.cbz', const ZipWriteFormat(), 12);
    await pack('A/A c2.cb7', const SevenZWriteFormat(), 2);
    await pack('A/A c3.cbt', const TarWriteFormat(), 3);
    await File('${manga.path}/A/A c4.cbz').writeAsString('not an archive');

    final container = open();
    final library = container.read(localLibraryProvider.notifier);
    expect(await container.read(localLibraryProvider.future), isNotNull);
    expect(await library.addFolder(), isTrue);

    final source = await container.read(sourceProvider(localSourceId).future);
    final entry = (await source.search('a', MediaType.manga, 1)).entries.single;
    expect(entry.title, 'A');
    expect(await File.fromUri(entry.cover!.url).readAsBytes(), _pixel);

    final details = await source.details(entry.id, MediaType.manga);
    final units = details.units;
    expect([for (final unit in units) unit.number], [1, 2, 3, 4]);
    final pages = await source.pages(units[0].id);
    expect(await arrive(pages), 12);
    expect(await arrive(await source.pages(units[1].id)), 2);
    expect(await arrive(await source.pages(units[2].id)), 3);
    // What was unpacked before is still there.
    expect(
      [for (final p in await source.pages(units[0].id)) p.url],
      [for (final p in pages) p.url],
    );
    await expectLater(
      source.pages(units[3].id),
      throwsA(isA<SourceException>()),
    );

    await File('${manga.path}/A/A c4.cbz').delete();
    await pack('B/1.cbz', const ZipWriteFormat(), 1);
    await library.scan();
    final now = container.read(localLibraryProvider).requireValue;
    expect([for (final m in now.titles) m.name], ['A', 'B']);
    expect(now.titles.first.units, hasLength(3));
  });

  test('videos are anime, with the subtitles next to them', () async {
    for (final name in ['01.mkv', '02.mkv', '02.en.srt', 'cover.png']) {
      final file = File('${manga.path}/Sky/$name');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(_pixel);
    }
    await pack('Sky c1.cbz', const ZipWriteFormat(), 1);
    final container = open();
    await container.read(localLibraryProvider.notifier).addFolder();
    final source = await container.read(sourceProvider(localSourceId).future);
    Future<MediaEntry> find(MediaType type) async =>
        (await source.search('sky', type, 1)).entries.single;
    final anime = await find(MediaType.anime);
    expect((anime.id, anime.title), ('anime/Sky', 'Sky'));
    expect(await File.fromUri(anime.cover!.url).readAsBytes(), _pixel);
    expect((await find(MediaType.manga)).id, 'Sky');

    final units = (await source.details(anime.id, MediaType.anime)).units;
    expect(units.map((unit) => unit.title), ['Episode 1', 'Episode 2']);
    final [stream] = await source.streams(units.last.id);
    expect(stream.file.url.toFilePath(), '${manga.path}/Sky/02.mkv');
    expect(stream.subtitles.single.language, 'en');
    expect((await source.streams(units.first.id)).single.subtitles, isEmpty);
  });

  test('remembers the index, also while the folder is away', () async {
    await pack('A/1.cbz', const ZipWriteFormat(), 1);
    await open().read(localLibraryProvider.notifier).addFolder();

    await manga.rename('${temp.path}/away');
    final library = open();
    // The folders are read from the database when the app starts.
    final notifier = library.read(localLibraryProvider.notifier);
    await notifier.addFolder();
    final now = library.read(localLibraryProvider).requireValue;
    expect(now.problem, contains('My Manga'));
  });
}
