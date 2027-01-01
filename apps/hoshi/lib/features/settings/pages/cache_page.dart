import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/cache/caches.dart';
import '../../../core/downloads/downloads.dart';
import '../../../core/downloads/places.dart';
import '../../../core/format.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/widgets/floating_sheet.dart';
import '../../../core/widgets/message_view.dart';
import '../settings_widgets.dart';

/// How much room there still is where Hoshi keeps its files.
final _spaceProvider = FutureProvider.autoDispose<DiskSpace?>(
  (ref) async => spaceAt((await ref.watch(temporaryFolderProvider)()).path),
);

/// What Hoshi keeps to be quicker: how much it is, how much it may become, and
/// ways to be rid of it.
class CachePage extends ConsumerStatefulWidget {
  const CachePage({super.key});

  @override
  ConsumerState<CachePage> createState() => _CachePageState();
}

class _CachePageState extends ConsumerState<CachePage> {
  /// What is being cleared.
  final _busy = <CacheKind>{};

  Future<void> _clear(Iterable<CacheKind> kinds, String done) async {
    setState(() => _busy.addAll(kinds));
    final caches = ref.read(cachesProvider);
    var message = done;
    try {
      for (final kind in kinds) {
        await caches.clear(kind);
      }
    } on Object catch (error) {
      message = errorMessage(error);
    }
    if (!mounted) return;
    ref
      ..invalidate(cacheUseProvider)
      ..invalidate(_spaceProvider);
    setState(_busy.clear);
    showMessage(context, message);
  }

  Future<void> _change(NumberSetting setting, double value) async {
    await ref.change(setting, value);
    await ref.read(cachesProvider).trim();
    if (mounted) ref.invalidate(cacheUseProvider);
  }

  Widget _limit(
    String title,
    IconData icon,
    NumberSetting setting,
    String Function(double value) label,
  ) => ControlRow(
    title: title,
    icon: icon,
    child: DropdownButton<double>(
      value: ref.setting(setting),
      underline: const SizedBox.shrink(),
      alignment: AlignmentDirectional.centerEnd,
      borderRadius: BorderRadius.circular(18),
      items: [
        for (final value in setting.options)
          DropdownMenuItem(
            value: value,
            alignment: AlignmentDirectional.centerEnd,
            child: Text(label(value)),
          ),
      ],
      onChanged: (value) => value == null ? null : _change(setting, value),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(cacheUseProvider);
    final use = value.value;
    final space = ref.watch(_spaceProvider).value;
    final downloads = (ref.watch(downloadsProvider).value ?? const []).fold(
      0,
      (sum, item) => sum + item.row.bytes,
    );
    final all = use == null
        ? 0
        : use.values.fold(0, (sum, one) => sum + one.bytes);
    String room(double megabytes) => megabytes == 0
        ? 'No limit'
        : megabytes >= 1000
        ? '${plainNumber(megabytes / 1000)} GB'
        : '${megabytes.round()} MB';
    return SettingsScaffold(
      title: 'Storage',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 4, gutter, 0),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: value.hasError && use == null
                  ? Text(errorMessage(value.error!))
                  : _Overview(use, all: all, free: space?.free),
            ),
          ),
        ),
        SettingsSection('What is kept', [
          for (final kind in CacheKind.values)
            _KindRow(
              kind,
              use?[kind],
              busy: _busy.contains(kind),
              onClear: () => _clear([kind], '${kind.label} cleared'),
            ),
          ListTile(
            leading: const RowIcon(
              Icons.cleaning_services_rounded,
              danger: true,
            ),
            title: const Text('Clear all of it'),
            textColor: Theme.of(context).colorScheme.error,
            enabled: all > 0 && _busy.isEmpty,
            onTap: () async {
              if (await confirm(
                context,
                title: 'Clear ${formatBytes(all)}?',
                message:
                    'Covers and pages are loaded again when you see them. '
                    'Your lists, history and downloads stay.',
                action: 'Clear',
                icon: Icons.cleaning_services_rounded,
              )) {
                await _clear(CacheKind.values, 'All clear');
              }
            },
          ),
        ], note: 'Nothing here is lost for good. Hoshi loads it again.'),
        SettingsSection(
          'How much may be kept',
          [
            _limit('Covers', Icons.image_rounded, Settings.coverRoom, room),
            _limit(
              'Pages',
              Icons.auto_stories_rounded,
              Settings.pageRoom,
              room,
            ),
            _limit(
              'Forget pictures after',
              Icons.hourglass_bottom_rounded,
              Settings.cacheDays,
              (days) => days == 0 ? 'Never' : '${days.round()} days',
            ),
            _limit(
              'Unpacked chapters',
              Icons.unarchive_rounded,
              Settings.unpackedChapters,
              (count) =>
                  count == 1 ? 'The last one' : 'The last ${count.round()}',
            ),
          ],
          note:
              'When there is too much, what you have not seen for the longest '
              'time goes first.',
        ),
        SettingsSection('Downloads', [
          LinkRow(
            'Downloads',
            icon: Icons.download_rounded,
            subtitle: downloads == 0
                ? 'None. They only go when you delete them'
                : '${formatBytes(downloads)}, until you delete them',
            onTap: () => context.push(Routes.downloads),
          ),
        ]),
      ],
    );
  }
}

/// Within a sentence, where "Yesterday" would look odd.
String _day(BuildContext context, DateTime date) {
  final day = formatDay(context, date);
  return day.contains(RegExp(r'\d')) ? day : day.toLowerCase();
}

/// Colours that can be told apart with any kind of sight, next to each other
/// in this order.
Color _colorOf(BuildContext context, CacheKind kind) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return Color(switch (kind) {
    CacheKind.covers => dark ? 0xFF338CED : 0xFF257DE0,
    CacheKind.pages => dark ? 0xFFE76624 : 0xFFF47230,
    CacheKind.unpacked => dark ? 0xFF00A888 : 0xFF00B894,
    CacheKind.facts => dark ? 0xFFD28E05 : 0xFFF2A600,
    CacheKind.updates => dark ? 0xFFE24D8B : 0xFFEE7FAC,
    CacheKind.web => dark ? 0xFF8B6BE8 : 0xFF7350D8,
  });
}

class _Overview extends StatelessWidget {
  const _Overview(this.use, {required this.all, required this.free});

  /// Null while it is being counted.
  final Map<CacheKind, CacheUse>? use;
  final int all;
  final int? free;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          use == null ? 'Counting' : formatBytes(all),
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 2),
        Text(
          [
            'kept to be quicker',
            if (free != null) '${formatBytes(free!)} free on this device',
          ].join(', '),
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 18),
        // The rows below say the same in words.
        ExcludeSemantics(
          child: SizedBox(
            height: 14,
            child: all == 0
                ? DecoratedBox(
                    decoration: ShapeDecoration(
                      color: colors.surfaceContainerHighest,
                      shape: const StadiumBorder(),
                    ),
                    child: const SizedBox.expand(),
                  )
                : Row(
                    spacing: 2,
                    children: [
                      for (final MapEntry(key: kind, value: one)
                          in use!.entries)
                        if (one.bytes > 0)
                          Expanded(
                            // Never thinner than can be seen.
                            flex: (one.bytes * 1000 ~/ all).clamp(12, 1000),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: _colorOf(context, kind),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _KindRow extends StatelessWidget {
  const _KindRow(
    this.kind,
    this.use, {
    required this.busy,
    required this.onClear,
  });

  final CacheKind kind;
  final CacheUse? use;
  final bool busy;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final use = this.use;
    final filled = use != null && use.count > 0;
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      leading: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: _colorOf(context, kind),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      minLeadingWidth: 14,
      title: Text(kind.label),
      subtitle: Text(
        [
          kind.note,
          if (filled)
            [
              use.bytes < 1000 ? 'Under 1 KB' : formatBytes(use.bytes),
              kind == CacheKind.facts
                  ? 'for ${use.count} anime'
                  : '${use.count} ${use.count == 1 ? 'file' : 'files'}',
              if (use.oldest case final oldest?
                  when DateTime.now().difference(oldest).inDays > 0)
                'the oldest from ${_day(context, oldest)}',
            ].join(', '),
        ].join('\n'),
      ),
      trailing: busy
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            )
          : TextButton(
              onPressed: filled ? onClear : null,
              child: Text(use != null && !filled ? 'Empty' : 'Clear'),
            ),
    );
  }
}
