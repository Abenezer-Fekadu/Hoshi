import 'package:source_api/source_api.dart';

import '../../core/sources/open_unit.dart';

/// A chapter in the reader, with its pages.
class ReaderChapter {
  const ReaderChapter(this.open, this.pages);

  final OpenUnit open;
  final List<RemoteFile> pages;

  String get id => open.unit.id;
  int get last => pages.length - 1;
}

/// What the person moves through: the pages of all chapters that are open, and
/// between them where one ends and the next begins.
sealed class ReaderItem {
  const ReaderItem();

  /// Stays the same when chapters are added before or after it.
  Object get key;
}

/// One page, or two that lie next to each other.
class PagesItem extends ReaderItem {
  const PagesItem(this.chapter, this.pages);

  final ReaderChapter chapter;
  final List<int> pages;

  @override
  Object get key => (chapter.id, pages.first);
}

/// Between two chapters. One of them is null where it is not open, because it
/// is still being loaded or does not exist.
class JoinItem extends ReaderItem {
  const JoinItem(this.before, this.after);

  final ReaderChapter? before;
  final ReaderChapter? after;

  @override
  Object get key => (before?.id, before == null ? after!.id : null);

  /// Which chapter somebody is in who looks at this. The one they came from.
  ReaderChapter sideOf(ReaderChapter now) =>
      after == null || before?.id == now.id ? before! : after!;
}

/// How many chapters a source leaves out between these two.
int missingBetween(MediaUnit? before, MediaUnit? after) {
  final from = before?.number, to = after?.number;
  if (from == null || to == null) return 0;
  final count = to.floor() - from.floor() - 1;
  return count < 0 ? 0 : count;
}

/// Everything in [chapters] in order. [spreads] says which pages of so many
/// are shown together. With [leading] there is something before the first one.
/// Without [cards] one chapter begins right after the other, unless something
/// is missing there.
List<ReaderItem> itemsOf(
  List<ReaderChapter> chapters, {
  required bool leading,
  bool cards = true,
  List<List<int>> Function(int count)? spreads,
}) => [
  if (leading) JoinItem(null, chapters.first),
  for (final (index, chapter) in chapters.indexed) ...[
    for (final pages
        in spreads?.call(chapter.pages.length) ??
            [
              for (var i = 0; i < chapter.pages.length; i++) [i],
            ])
      PagesItem(chapter, pages),
    if (index + 1 == chapters.length)
      JoinItem(chapter, null)
    else if (chapters[index + 1] case final after
        when cards || missingBetween(chapter.open.unit, after.open.unit) > 0)
      JoinItem(chapter, after),
  ],
];

extension FindItem on List<ReaderItem> {
  /// Where [page] of [chapter] is. After the last page comes the join, or
  /// what follows without one.
  int indexOfPage(ReaderChapter chapter, int page) {
    final start = indexWhere(
      (item) => item is PagesItem && item.chapter.id == chapter.id,
    );
    if (start < 0) return start;
    var index = start;
    while (index < length - 1) {
      switch (this[index]) {
        case PagesItem(chapter: final other) when other.id != chapter.id:
        case PagesItem(:final pages) when pages.last >= page || page < 0:
        case JoinItem():
          return index;
        case PagesItem():
      }
      index++;
    }
    return index;
  }

  /// Pictures of the next pages after [index], in this chapter and the one
  /// after it.
  Iterable<RemoteFile> filesAfter(int index) =>
      skip(index + 1)
          .whereType<PagesItem>()
          .expand((item) => item.pages.map((page) => item.chapter.pages[page]));
}
