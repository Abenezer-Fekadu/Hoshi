import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show RemoteFile;

import '../../core/preferences/preferences.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/links.dart';
import 'page_image.dart';

/// How the pages are laid out and which way they go.
@immutable
class ReaderLook {
  const ReaderLook(this.layout, this.direction);

  ReaderLook.of(AppPreferences preferences)
    : this(
        preferences.get(Settings.readerLayout),
        preferences.get(Settings.readerDirection),
      );

  static const webtoon = ReaderLook(ReaderLayout.strip, ReaderDirection.down);

  final ReaderLayout layout;
  final ReaderDirection direction;

  bool get isPaged => layout == ReaderLayout.paged;

  /// Scrolls freely, so there are no pages to turn by tapping.
  bool get isStrip => layout == ReaderLayout.strip;

  /// What [text] says, or null when it says nothing.
  static ReaderLook? decode(String text) {
    final parts = text.split(',');
    if (parts.length != 2) return null;
    final layout = ReaderLayout.values.asNameMap()[parts[0]];
    final direction = ReaderDirection.values.asNameMap()[parts[1]];
    return layout == null || direction == null
        ? null
        : ReaderLook(layout, direction);
  }

  String encode() => '${layout.name},${direction.name}';

  ReaderLook having({ReaderLayout? layout, ReaderDirection? direction}) =>
      ReaderLook(layout ?? this.layout, direction ?? this.direction);

  @override
  bool operator ==(Object other) =>
      other is ReaderLook &&
      other.layout == layout &&
      other.direction == direction;

  @override
  int get hashCode => Object.hash(layout, direction);
}

/// How the person wants [title] to open, or null when it is like the others.
ReaderLook? ownLook(AppPreferences preferences, TitleKey title) =>
    ReaderLook.decode(preferences.get(settingOfLook(title)));

TextSetting settingOfLook(TitleKey title) =>
    Settings.readerLook(title.sourceId, title.entryId);

/// Webtoons are several times as high as they are wide.
@visibleForTesting
bool isStripShaped(double ratio) => ratio > 2.3;

/// Whether a title is drawn as one long strip: because of where it is from
/// or, when no catalogue knows it, because its pages are that long.
final webtoonProvider = FutureProvider.autoDispose.family<bool, OpenChapter>((
  ref,
  chapter,
) async {
  // It is no reason to keep anybody from reading.
  const patience = Duration(seconds: 4);
  final link = await ref.watch(linkProvider(chapter.title).future);
  if (link != null) {
    try {
      final details = await ref
          .watch(catalogDetailsProvider(link.anilistId).future)
          .timeout(patience);
      if (details.media.country case final country?) return country != 'JP';
    } on Object catch (error) {
      debugPrint('Nobody says where this is from: $error');
    }
  }
  final pages = await ref.watch(
    pagesProvider((sourceId: chapter.title.sourceId, unitId: chapter.unitId))
        .future,
  );
  final ratio = await _ratioOf(
    readerImage(pages[measuredPage(pages)], crop: false),
  ).timeout(patience, onTimeout: () => null);
  return ratio != null && isStripShaped(ratio);
});

/// The page that says what shape the others are. The first one is often a cover
/// or a notice.
int measuredPage(List<RemoteFile> pages) => pages.length > 2 ? 1 : 0;

typedef OpenChapter = ({TitleKey title, String unitId});

/// Height divided by width. Null when the picture does not load.
Future<double?> _ratioOf(ImageProvider image) {
  final found = Completer<double?>();
  final stream = image.resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  void end(double? ratio) {
    if (!found.isCompleted) found.complete(ratio);
    scheduleMicrotask(() => stream.removeListener(listener));
  }

  listener = ImageStreamListener((info, _) {
    end(info.image.height / info.image.width);
    info.dispose();
  }, onError: (_, _) => end(null));
  stream.addListener(listener);
  return found.future;
}
