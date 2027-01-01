import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../core/database/database.dart' show UnitProgress;
import '../../core/library_repository.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../settings/settings_widgets.dart' show ControlRow;

enum _Span {
  hour('Hour', Duration(hours: 1)),
  day('Day', Duration(days: 1)),
  week('Week', Duration(days: 7)),
  all('All');

  const _Span(this.label, [this.length]);

  final String label;
  final Duration? length;
}

typedef _Wish = ({MediaType? type, _Span span, bool keepFinished});

/// Asks what to forget, forgets it and offers to undo that.
Future<void> showClearHistory(
  BuildContext context,
  WidgetRef ref, {
  MediaType? type,
}) async {
  final library = ref.read(libraryRepositoryProvider);
  final wish = await showFloatingSheet<_Wish>(
    context,
    title: 'Clear history',
    subtitle: 'Your lists and saved titles are kept',
    icon: Icons.delete_sweep_rounded,
    builder: (_) => _Clear(type),
  );
  if (wish == null) return;
  final (:span, :keepFinished, type: chosen) = wish;
  final rows = await library.clearHistory(
    type: chosen,
    since: span.length == null ? null : DateTime.now().subtract(span.length!),
    keepFinished: keepFinished,
  );
  if (context.mounted) {
    offerUndo(
      context,
      library,
      rows.isEmpty ? 'There was nothing to clear' : 'History cleared',
      rows,
    );
  }
}

void offerUndo(
  BuildContext context,
  LibraryRepository library,
  String message,
  List<UnitProgress> rows,
) => showMessage(
  context,
  message,
  action: rows.isEmpty
      ? null
      : SnackBarAction(
          label: 'Undo',
          onPressed: () => library.putBack(rows).ignore(),
        ),
);

class _Clear extends StatefulWidget {
  const _Clear(this.type);

  final MediaType? type;

  @override
  State<_Clear> createState() => _ClearState();
}

class _ClearState extends State<_Clear> {
  late var _type = widget.type;
  var _span = _Span.all;
  var _keepFinished = true;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
      children: [
        ControlRow(
          title: 'Of',
          icon: Icons.category_rounded,
          child: PillSwitch<MediaType?>(
            options: const {
              null: 'All',
              MediaType.anime: 'Anime',
              MediaType.manga: 'Manga',
            },
            value: _type,
            onChanged: (type) => setState(() => _type = type),
          ),
        ),
        ControlRow(
          title: 'From the last',
          icon: Icons.schedule_rounded,
          child: PillSwitch(
            options: {for (final span in _Span.values) span: span.label},
            optionWidth: 58,
            value: _span,
            onChanged: (span) => setState(() => _span = span),
          ),
        ),
        SwitchListTile(
          title: const Text('Keep what is finished marked'),
          subtitle: Text(
            _keepFinished
                ? 'Only when you watched or read it is forgotten'
                : 'Episodes and chapters look new again',
          ),
          value: _keepFinished,
          onChanged: (on) => setState(() => _keepFinished = on),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            ),
            onPressed: () => Navigator.pop(context, (
              type: _type,
              span: _span,
              keepFinished: _keepFinished,
            )),
            child: const Text('Clear history'),
          ),
        ),
      ],
    );
  }
}
