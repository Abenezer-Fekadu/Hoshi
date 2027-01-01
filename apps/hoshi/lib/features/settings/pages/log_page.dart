import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/log/app_log.dart';
import '../../../core/widgets/floating.dart';
import '../../../core/widgets/message_view.dart';
import '../../../core/widgets/page_header.dart';
import 'advanced_page.dart';

/// What the app was doing since it was opened, the last thing first.
class LogPage extends ConsumerStatefulWidget {
  const LogPage({super.key});

  @override
  ConsumerState<LogPage> createState() => _LogPageState();
}

class _LogPageState extends ConsumerState<LogPage> {
  LogLevel? _only;

  /// Since when, for something that has just happened.
  DateTime? _since;

  Future<void> _clear() async {
    await AppLog.instance.clear();
    if (mounted) showMessage(context, 'Log deleted');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PageColumn(
      child: ListenableBuilder(
        listenable: AppLog.instance,
        builder: (context, _) {
          final entries = [
            for (final entry in AppLog.instance.entries.reversed)
              if ((_only == null || entry.level == _only) &&
                  (_since == null || entry.at.isAfter(_since!)))
                entry,
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                title: 'Log',
                back: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [
                    FloatingIconButton(
                      icon: Icons.copy_rounded,
                      label: 'Copy',
                      onTap: () => copyLog(context, entries.reversed.toList()),
                    ),
                    FloatingIconButton(
                      icon: Icons.ios_share_rounded,
                      label: 'Save to a file',
                      onTap: () => saveLog(context, ref),
                    ),
                    FloatingIconButton(
                      icon: Icons.delete_sweep_rounded,
                      label: 'Delete the log',
                      onTap: _clear,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final (level, label) in const [
                      (null, 'All'),
                      (LogLevel.problem, 'Problems'),
                      (LogLevel.request, 'Requests'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        showCheckmark: false,
                        selected: _only == level,
                        onSelected: (_) => setState(() => _only = level),
                      ),
                    ChoiceChip(
                      label: const Text('Last 2 minutes'),
                      showCheckmark: false,
                      selected: _since != null,
                      onSelected: (on) => setState(
                        () => _since = on
                            ? DateTime.now().subtract(
                                const Duration(minutes: 2),
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: entries.isEmpty
                    ? const MessageView(
                        icon: Icons.receipt_long_rounded,
                        title: 'Nothing here',
                        message:
                            'What goes wrong from now on is written down here.',
                      )
                    : ListView.builder(
                        padding: EdgeInsets.fromLTRB(
                          gutter,
                          0,
                          gutter,
                          BottomClearance.of(context),
                        ),
                        itemCount: entries.length,
                        itemBuilder: (context, index) => _Line(entries[index]),
                      ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.entry);

  final LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final time = entry.at.toIso8601String().substring(11, 19);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(
            time,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Expanded(
            child: SelectableText(
              entry.text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: entry.level == LogLevel.problem
                    ? colors.error
                    : entry.level == LogLevel.request
                    ? colors.onSurfaceVariant
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
