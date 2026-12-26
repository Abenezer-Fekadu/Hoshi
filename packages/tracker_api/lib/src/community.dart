import 'package:source_api/source_api.dart' show RemoteFile;

import 'media.dart';
import 'tracker.dart';

/// What somebody has watched or read so far.
class ProfileFigures {
  const ProfileFigures({
    required this.titles,
    required this.units,
    this.minutes,
    this.meanScore,
  });

  final int titles;

  /// Episodes or chapters.
  final int units;
  final int? minutes;

  /// From 0 to 100. Null when nothing was rated.
  final double? meanScore;
}

/// Somebody at a service, as they show themselves there.
class Profile {
  const Profile({
    required this.account,
    this.about = '',
    this.banner,
    this.link,
    this.since,
    this.anime,
    this.manga,
    this.genres = const [],
    this.favouriteAnime = const [],
    this.favouriteManga = const [],
    this.isFollowed = false,
    this.followsBack = false,
  });

  final Account account;
  final String about;
  final RemoteFile? banner;

  /// Their page at the service.
  final Uri? link;
  final DateTime? since;
  final ProfileFigures? anime;
  final ProfileFigures? manga;

  /// What they watch most, and how often.
  final List<({String name, int count})> genres;
  final List<CatalogMedia> favouriteAnime;
  final List<CatalogMedia> favouriteManga;

  /// Whether the person who is signed in follows them, and the other way.
  final bool isFollowed;
  final bool followsBack;
}

/// Something somebody did lately: watched an episode, or wrote a few words.
class Story {
  const Story({
    required this.id,
    required this.by,
    required this.at,
    required this.text,
    this.media,
    this.picture,
    this.link,
    this.likes = 0,
    this.isLiked = false,
    this.replies = 0,
  });

  /// Higher for what is newer.
  final int id;
  final Account by;
  final DateTime at;
  final String text;
  final CatalogMedia? media;
  final RemoteFile? picture;
  final Uri? link;
  final int likes;
  final bool isLiked;
  final int replies;
}

/// A service that tells about its members.
abstract interface class Profiles {
  /// [id] is somebody else. Not every service has them.
  Future<Profile> profile(String token, {int? id});
}

/// A service whose members follow each other and see what the others do.
abstract interface class Community implements Profiles {
  /// What happened after [since], newest first: of everybody [token] follows,
  /// or of one person.
  Future<List<Story>> stories(String token, {required DateTime since, int? of});

  /// Likes it, or takes that back. Returns how it is afterwards.
  Future<({bool isLiked, int likes})> like(String token, int storyId);

  /// Follows somebody, or stops. Returns how it is afterwards.
  Future<bool> follow(String token, int id);

  /// Who follows somebody, or whom they follow.
  Future<({List<Account> people, bool more})> people(
    String token,
    int id, {
    required bool followers,
    int page = 1,
  });
}
