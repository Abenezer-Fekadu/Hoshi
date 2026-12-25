import 'package:source_api/source_api.dart' show MediaType;
import 'package:test/test.dart';
import 'package:tracker_api/tracker_api.dart';

void main() {
  test('a list survives being written and read', () {
    final entry = ListEntry(
      id: 9,
      status: ListStatus.repeating,
      progress: 12,
      volumes: 3,
      score: 85,
      repeats: 2,
      startedOn: DateTime(2024, 3, 9),
      notes: 'Best <3 & ]]> more',
    );
    for (final type in MediaType.values) {
      final text = ListFile(type, [
        (mal: 5, title: 'A & B', entry: entry),
      ]).write(userName: 'me');
      final read = ListFile.parse(text);
      expect(read.type, type);
      final (:mal, :title, entry: back) = read.titles.single;
      expect((mal, title), (5, 'A & B'));
      expect(back.status, ListStatus.repeating);
      expect((back.progress, back.score, back.repeats), (12, 90, 2));
      expect(back.volumes, type == MediaType.manga ? 3 : 0);
      expect((back.startedOn, back.finishedOn), (DateTime(2024, 3, 9), null));
      expect(back.notes, 'Best <3 & ]] > more');
    }
  });

  test("reads MyAnimeList's own file", () {
    final file = ListFile.parse('''
<?xml version="1.0" encoding="UTF-8" ?>
<!-- Created by XML Export feature at MyAnimeList.net -->
<myanimelist>
<myinfo><user_id>1</user_id><user_name>x</user_name>
<user_export_type>1</user_export_type></myinfo>
<anime>
<series_animedb_id>21</series_animedb_id>
<series_title><![CDATA[One Piece]]></series_title>
<series_type>TV</series_type><series_episodes>0</series_episodes>
<my_id>0</my_id><my_watched_episodes>1100</my_watched_episodes>
<my_start_date>2010-00-00</my_start_date>
<my_finish_date>0000-00-00</my_finish_date>
<my_rated></my_rated><my_score>10</my_score>
<my_status>On-Hold</my_status>
<my_comments><![CDATA[]]></my_comments>
<my_times_watched>0</my_times_watched><my_rewatching>0</my_rewatching>
<update_on_import>0</update_on_import>
</anime>
<anime><series_animedb_id>0</series_animedb_id></anime>
</myanimelist>''');
    final title = file.titles.single;
    expect((title.mal, title.title), (21, 'One Piece'));
    expect(title.entry.status, ListStatus.paused);
    expect((title.entry.progress, title.entry.score), (1100, 100));
    expect(title.entry.startedOn, isNull);
  });

  test('anything else is refused', () {
    for (final text in ['', '{}', '<html></html>', '<myanimelist>']) {
      expect(() => ListFile.parse(text), throwsA(isA<TrackerException>()));
    }
  });

  group('catching up', () {
    const watching = ListEntry(
      id: 1,
      status: ListStatus.current,
      progress: 5,
      score: 70,
    );
    ListEntry at(ListStatus status, int progress, {int score = 0}) =>
        ListEntry(id: 2, status: status, progress: progress, score: score);

    test('adds what is missing and moves forward', () {
      expect(catchUp(watching, null)!.progress, 5);
      final change = catchUp(watching, at(ListStatus.planning, 0))!;
      expect((change.status, change.progress), (ListStatus.current, 5));
      expect(change.score, 70);
      final done = catchUp(
        at(ListStatus.completed, 5),
        at(ListStatus.current, 5),
      )!;
      expect((done.status, done.progress), (ListStatus.completed, null));
    });

    test('takes nothing back', () {
      expect(catchUp(watching, at(ListStatus.dropped, 9, score: 20)), isNull);
      expect(catchUp(watching, at(ListStatus.paused, 5, score: 20)), isNull);
      expect(catchUp(watching, at(ListStatus.completed, 1, score: 1)), isNull);
      expect(
        catchUp(at(ListStatus.completed, 12), at(ListStatus.repeating, 3)),
        isNull,
      );
    });
  });
}
