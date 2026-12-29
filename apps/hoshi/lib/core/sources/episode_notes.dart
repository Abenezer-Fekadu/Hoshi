import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart' show EpisodeStill, EpisodeStills;

import '../preferences/preferences.dart';
import '../tracking/catalogue_providers.dart';
import '../tracking/links.dart';
import 'episode_facts.dart';
import 'source_providers.dart';

/// What an episode is about, as far as anybody says.
@immutable
class EpisodeNote {
  const EpisodeNote({
    this.name,
    this.image,
    this.description,
    this.length,
    this.airedOn,
  });

  static const nothing = EpisodeNote();

  /// Without its number.
  final String? name;
  final RemoteFile? image;
  final String? description;
  final Duration? length;
  final DateTime? airedOn;

  bool get isEmpty => image == null && description == null;

  /// What is missing here is taken from [other].
  EpisodeNote or(EpisodeNote? other) => other == null
      ? this
      : EpisodeNote(
          name: name ?? other.name,
          image: image ?? other.image,
          description: description ?? other.description,
          length: length ?? other.length,
          airedOn: airedOn ?? other.airedOn,
        );
}

/// The notes on all episodes of an anime, by number.
@immutable
class EpisodeNotes {
  const EpisodeNotes(this._byNumber, {this.usualLength});

  static const none = EpisodeNotes({});

  final Map<int, EpisodeNote> _byNumber;

  /// How long most of its episodes are.
  final Duration? usualLength;

  /// What the source itself says comes first.
  EpisodeNote of(MediaUnit unit) {
    final number = unit.number;
    return EpisodeNote(
          image: unit.image,
          description: unit.description,
          length: unit.length,
          airedOn: unit.publishedAt,
        )
        .or(
          number == null || number != number.roundToDouble()
              ? null
              : _byNumber[number.round()],
        )
        .or(EpisodeNote(length: usualLength));
  }

  /// Puts the pictures of AniList next to what [answer] of ani.zip says.
  static EpisodeNotes merge(EpisodeStills? stills, Object? answer) {
    final notes = readNotes(answer);
    for (final EpisodeStill(:number, :title, :image)
        in stills?.episodes ?? const <EpisodeStill>[]) {
      final known = EpisodeNote(name: title, image: image);
      notes[number] = notes[number]?.or(known) ?? known;
    }
    final minutes = stills?.minutes;
    return EpisodeNotes(
      notes,
      usualLength: minutes == null ? null : Duration(minutes: minutes),
    );
  }

  static final _source = RegExp(r'\n\s*\(?Source: [^\n]*\s*$');

  /// Nothing promises the form of this answer, so whatever looks different is
  /// left out.
  @visibleForTesting
  static Map<int, EpisodeNote> readNotes(Object? answer) {
    if (answer is! Map || answer['episodes'] is! Map) return {};
    String? text(Object? value) {
      if (value is! String) return null;
      // Apostrophes come as backticks, and some say where they are from.
      final tidy = value.replaceAll('`', "'").replaceFirst(_source, '').trim();
      return tidy.isEmpty ? null : tidy;
    }

    final notes = <int, EpisodeNote>{};
    for (final MapEntry(:key, :value) in (answer['episodes'] as Map).entries) {
      // Specials are called S1 and so on.
      final number = int.tryParse('$key');
      if (number == null || value is! Map) continue;
      final titles = value['title'];
      final image = Uri.tryParse(text(value['image']) ?? '');
      final minutes = value['runtime'] ?? value['length'];
      notes[number] = EpisodeNote(
        name: titles is Map
            ? text(titles['en']) ?? text(titles['x-jat'])
            : text(titles),
        image:
            image != null && (image.isScheme('https') || image.isScheme('http'))
            ? RemoteFile(image)
            : null,
        description: text(value['overview']) ?? text(value['summary']),
        length: minutes is num && minutes > 0
            ? Duration(minutes: minutes.round())
            : null,
        airedOn: DateTime.tryParse(
          text(value['airdate']) ?? text(value['airDate']) ?? '',
        ),
      );
    }
    return notes;
  }
}

/// Pictures, names and descriptions for the episodes of a title.
final episodeNotesProvider = FutureProvider.autoDispose
    .family<EpisodeNotes, TitleKey>((ref, key) async {
      if (key.type != MediaType.anime) return EpisodeNotes.none;
      final more = ref.watch(
        preferencesProvider.select((p) => p.get(Settings.episodeNotes)),
      );
      final id = (await ref.watch(linkProvider(key).future))?.ids.anilist;
      if (id == null || !more) return EpisodeNotes.none;
      final catalogue = ref.watch(catalogueProvider);
      final facts = ref.watch(episodeFactsProvider);
      final (stills, answer) = await (
        // One does without the other.
        catalogue
            .episodes(id)
            .then<EpisodeStills?>((found) => found)
            .onError<Object>((_, _) => null),
        facts.notes(id),
      ).wait;
      if (stills != null || answer != null) {
        ref.keepFor(const Duration(hours: 1));
      }
      return EpisodeNotes.merge(stills, answer);
    });

/// "7. The name of it", when the source only counts its episodes.
String episodeName(MediaUnit unit, EpisodeNote note) {
  final name = note.name;
  final number = unit.number;
  if (name == null || number == null || !_onlyNumber.hasMatch(unit.title)) {
    return unit.title;
  }
  final shown = number == number.roundToDouble()
      ? '${number.round()}'
      : '$number';
  return _onlyNumber.hasMatch(name) ? unit.title : '$shown. $name';
}

final _onlyNumber = RegExp(
  r'^\s*(episode|épisode|episodio|folge|ep\.?|e)?\s*#?\d+(\.\d+)?\s*$',
  caseSensitive: false,
);
