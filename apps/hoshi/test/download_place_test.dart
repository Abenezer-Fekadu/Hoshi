import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/downloads/places.dart';

void main() {
  test('downloads do not go between files of the person', () {
    expect(placeWithin('/s/Movies/Anime', isEmpty: true), '/s/Movies/Anime');
    expect(placeWithin('/s/Pictures', isEmpty: false), '/s/Pictures/Hoshi');
    expect(placeWithin('/s/My/Hoshi', isEmpty: false), '/s/My/Hoshi');
  });

  test('tries whether a folder can be written to', () async {
    final root = await Directory.systemTemp.createTemp('hoshi');
    addTearDown(() => root.delete(recursive: true));
    final fine = Directory('${root.path}/new');
    expect(await canWriteTo(fine.path), isTrue);
    expect(await fine.list().isEmpty, isTrue);
    final file = await File('${root.path}/file').create();
    expect(await canWriteTo('${file.path}/below'), isFalse);
  });
}
