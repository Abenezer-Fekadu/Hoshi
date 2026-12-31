import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../preferences/preferences.dart';

/// A title on the person's list whose last episode or chapter was finished.
typedef FinishedTitle = ({MediaType type, int id});

/// Shown by the app's frame once the reader or player is closed.
final finishedTitleProvider =
    NotifierProvider<FinishedTitleNotifier, FinishedTitle?>(
      FinishedTitleNotifier.new,
    );

class FinishedTitleNotifier extends Notifier<FinishedTitle?> {
  @override
  FinishedTitle? build() => null;

  /// Asks about [title] if [entry] has just reached the end of it and there is
  /// something left to say.
  void reached(FinishedTitle title, ListEntry entry, int? unitCount) {
    if (unitCount == null ||
        entry.progress < unitCount ||
        !ref.read(preferencesProvider).get(Settings.rateFinished)) {
      return;
    }
    if (entry.status == ListStatus.completed && entry.score > 0) return;
    state = title;
  }

  /// It was not the end after all.
  void withdraw(int id) {
    if (state?.id == id) state = null;
  }

  FinishedTitle? take() {
    final title = state;
    state = null;
    return title;
  }
}
