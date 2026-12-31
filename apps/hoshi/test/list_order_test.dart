import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/tracking/list_order.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

void main() {
  test('leaves out what has nothing new or has ended', () {
    final now = DateTime(2027);
    ListItem item(
      AiringStatus status,
      int progress, {
      ListStatus list = ListStatus.current,
      int? count = 12,
    }) => ListItem(
      CatalogMedia(
        ids: const MediaIds(anilist: 1),
        type: MediaType.anime,
        titles: const MediaTitles(english: 'One'),
        status: status,
        unitCount: count,
      ),
      ListEntry(id: 1, status: list, progress: progress),
    );
    bool isNew(ListItem item) =>
        isShown(item, onlyNew: true, onlyOngoing: false, now: now);
    bool goesOn(ListItem item) =>
        isShown(item, onlyNew: false, onlyOngoing: true, now: now);

    expect(isNew(item(AiringStatus.finished, 3)), isTrue);
    expect(isNew(item(AiringStatus.finished, 12)), isFalse);
    expect(isNew(item(AiringStatus.upcoming, 0)), isFalse);
    // Nobody says how far it is, so it stays.
    expect(isNew(item(AiringStatus.releasing, 12, count: null)), isTrue);
    expect(goesOn(item(AiringStatus.finished, 3)), isFalse);
    expect(goesOn(item(AiringStatus.releasing, 3)), isTrue);
    final done = item(AiringStatus.finished, 12, list: ListStatus.completed);
    expect(isNew(done), isTrue);
    expect(goesOn(done), isTrue);
  });
}
