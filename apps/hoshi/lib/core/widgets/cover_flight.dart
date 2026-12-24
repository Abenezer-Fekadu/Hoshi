import 'package:source_api/source_api.dart';

/// What a list already knows about a title. Handed to the title's page, which
/// can then show the cover at once and let it fly there from the list.
class CoverFlight {
  const CoverFlight({
    required this.from,
    required this.id,
    required this.title,
    required this.cover,
  });

  /// The list. One screen can show a title twice, and only the cover that was
  /// tapped should move.
  final String from;

  /// Tells the titles in the list apart.
  final Object id;
  final String title;
  final RemoteFile? cover;

  String get tag => '$from/$id';
}
