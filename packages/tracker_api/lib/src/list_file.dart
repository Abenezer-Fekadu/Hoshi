import 'package:source_api/source_api.dart' show MediaType;
import 'package:xml/xml.dart';

import 'exceptions.dart';
import 'media.dart';

/// One title in a [ListFile], which only knows MyAnimeList's number for it.
typedef FiledTitle = ({int mal, String title, ListEntry entry});

/// A list as a file, in the format of MyAnimeList's own export. MyAnimeList,
/// AniList and most other services can import it.
///
/// https://myanimelist.net/import.php
class ListFile {
  const ListFile(this.type, this.titles);

  /// Throws a [TrackerException] when [text] is something else.
  factory ListFile.parse(String text) {
    try {
      // Notes copied from elsewhere can hold characters that XML forbids.
      final root = XmlDocument.parse(
        text.replaceAll(RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\ufeff]'), ''),
      ).rootElement;
      if (root.name.local != 'myanimelist') throw const FormatException();
      final kind = _text(root.getElement('myinfo'), 'user_export_type');
      final type = switch (kind) {
        '1' => MediaType.anime,
        '2' => MediaType.manga,
        _ when root.getElement('manga') != null => MediaType.manga,
        _ => MediaType.anime,
      };
      final titles = [
        for (final element in root.findElements(type.name))
          ?_read(type, element),
      ];
      return ListFile(type, titles);
    } on Exception catch (error) {
      throw TrackerException(
        'This file is not a list. Choose one that was exported from Hoshi or '
        'MyAnimeList.',
        cause: error,
      );
    }
  }

  final MediaType type;
  final List<FiledTitle> titles;

  /// [userName] is shown by some services before they import the file.
  String write({String userName = ''}) {
    final anime = type == MediaType.anime;
    final builder = XmlBuilder()
      ..processing('xml', 'version="1.0" encoding="UTF-8"');
    void field(String name, Object value) =>
        builder.element(name, nest: () => builder.text('$value'));
    void words(String name, String value) => builder.element(
      name,
      // The end of such a section cannot be part of it.
      nest: () => builder.cdata(value.replaceAll(']]>', ']] >')),
    );

    void title(FiledTitle filed) {
      final (:mal, :title, :entry) = filed;
      final again = entry.status == ListStatus.repeating;
      field(anime ? 'series_animedb_id' : 'manga_mangadb_id', mal);
      words(anime ? 'series_title' : 'manga_title', title);
      field('my_id', 0);
      if (anime) {
        field('my_watched_episodes', entry.progress);
      } else {
        field('my_read_volumes', entry.volumes);
        field('my_read_chapters', entry.progress);
      }
      field('my_start_date', _dateText(entry.startedOn));
      field('my_finish_date', _dateText(entry.finishedOn));
      // Like on the site, a low score does not become none.
      field(
        'my_score',
        entry.score == 0 ? 0 : (entry.score / 10).round().clamp(1, 10),
      );
      field('my_status', _statusName(type, entry.status));
      words('my_comments', entry.notes);
      field(anime ? 'my_times_watched' : 'my_times_read', entry.repeats);
      field(
        anime ? 'my_rewatching' : 'my_rereading',
        anime ? (again ? 1 : 0) : (again ? 'YES' : 'NO'),
      );
      // Without this MyAnimeList skips titles that are already on the list.
      field('update_on_import', 1);
    }

    builder.element(
      'myanimelist',
      nest: () {
        builder.element(
          'myinfo',
          nest: () {
            words('user_name', userName);
            field('user_export_type', anime ? 1 : 2);
            field('user_total_${type.name}', titles.length);
          },
        );
        for (final filed in titles) {
          builder.element(type.name, nest: () => title(filed));
        }
      },
    );
    return builder.buildDocument().toXmlString(pretty: true);
  }
}

FiledTitle? _read(MediaType type, XmlElement element) {
  final anime = type == MediaType.anime;
  final mal = _number(
    element,
    anime ? 'series_animedb_id' : 'manga_mangadb_id',
  );
  // Without a number nobody can say which title it is.
  if (mal < 1) return null;
  final again = _text(
    element,
    anime ? 'my_rewatching' : 'my_rereading',
  ).toLowerCase();
  return (
    mal: mal,
    title: _text(element, anime ? 'series_title' : 'manga_title'),
    entry: ListEntry(
      id: 0,
      status: again == '1' || again == 'yes'
          ? ListStatus.repeating
          : _status(_text(element, 'my_status')),
      progress: _number(
        element,
        anime ? 'my_watched_episodes' : 'my_read_chapters',
      ),
      volumes: anime ? 0 : _number(element, 'my_read_volumes'),
      score: _number(element, 'my_score').clamp(0, 10) * 10,
      repeats: _number(element, anime ? 'my_times_watched' : 'my_times_read'),
      startedOn: _date(_text(element, 'my_start_date')),
      finishedOn: _date(_text(element, 'my_finish_date')),
      notes: _text(element, 'my_comments'),
    ),
  );
}

String _text(XmlElement? parent, String name) =>
    parent?.getElement(name)?.innerText.trim() ?? '';

int _number(XmlElement parent, String name) {
  final value = int.tryParse(_text(parent, name)) ?? 0;
  return value < 0 ? 0 : value;
}

/// Unknown parts are written as zeros. A day that is not exact is left out.
DateTime? _date(String text) {
  if (!RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(text) || text.contains('-00')) {
    return null;
  }
  return text.startsWith('0000') ? null : DateTime.tryParse(text);
}

String _dateText(DateTime? date) => date == null
    ? '0000-00-00'
    : '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';

String _statusName(MediaType type, ListStatus status) {
  final anime = type == MediaType.anime;
  return switch (status) {
    ListStatus.current ||
    ListStatus.repeating => anime ? 'Watching' : 'Reading',
    ListStatus.planning => anime ? 'Plan to Watch' : 'Plan to Read',
    ListStatus.completed => 'Completed',
    ListStatus.paused => 'On-Hold',
    ListStatus.dropped => 'Dropped',
  };
}

/// Some programs write the numbers that MyAnimeList used to have for these.
ListStatus _status(String text) =>
    switch (text.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '')) {
      'completed' || '2' => ListStatus.completed,
      'onhold' || '3' => ListStatus.paused,
      'dropped' || '4' => ListStatus.dropped,
      'plantowatch' || 'plantoread' || '6' => ListStatus.planning,
      _ => ListStatus.current,
    };
