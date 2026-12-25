import 'package:source_api/source_api.dart' show RemoteFile;

import 'media.dart';

enum NoticeKind {
  /// Something about a title: a new season, a change, a removal.
  title,

  /// What other people did: replies, likes, followers.
  people,

  /// An article.
  news,
}

/// Something a service wants its members to know.
class Notice {
  const Notice({
    required this.id,
    required this.kind,
    required this.at,
    required this.title,
    this.text = '',
    this.picture,
    this.link,
    this.media,
  });

  /// The same each time it is asked for, and different at every service.
  final String id;
  final NoticeKind kind;
  final DateTime at;
  final String title;
  final String text;
  final RemoteFile? picture;

  /// The page about it.
  final Uri? link;

  /// The title it is about, if the service says so.
  final CatalogMedia? media;
}

/// A service with notifications of its own for each member. Reading them here
/// does not mark them as read there.
abstract interface class NoticeBoard {
  Future<List<Notice>> notices(String token);
}
