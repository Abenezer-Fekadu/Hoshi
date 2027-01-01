import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/downloads/downloads.dart';
import '../../core/format.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../settings/settings_widgets.dart';

/// Asks which version of [units] to download. Gives back its name, or null
/// when somebody changes their mind.
Future<String?> showQualitySheet(
  BuildContext context,
  TitleKey key,
  MediaEntry entry,
  List<MediaUnit> units,
) => showFloatingSheet<String>(
  context,
  title: 'Download in',
  subtitle: units.length == 1
      ? units.first.title
      : '${units.length} episodes, from ${units.first.title}',
  icon: Icons.high_quality_rounded,
  cover: entry.cover,
  builder: (_) =>
      _Versions((sourceId: key.sourceId, unitId: units.first.id), units.length),
);

/// What a site has of an episode. Forgotten once the sheet closes.
final _versionsProvider = FutureProvider.autoDispose
    .family<List<VideoOffer>, UnitKey>(
      (ref, key) => ref.watch(downloadServiceProvider).versions(key),
      retry: (_, _) => null,
    );

class _Versions extends ConsumerWidget {
  const _Versions(this.unit, this.count);

  final UnitKey unit;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Nothing to choose from: no need to ask.
    ref.listen(_versionsProvider(unit), (_, found) {
      if (found.value case [final only]) {
        Navigator.pop(context, only.stream.label);
      }
    });
    final versions = ref.watch(_versionsProvider(unit));
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: switch (versions) {
        AsyncValue(:final error?) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 14,
            children: [
              Text(errorMessage(error), textAlign: TextAlign.center),
              FilledButton.tonal(
                onPressed: () => ref.invalidate(_versionsProvider(unit)),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
        AsyncValue(value: final offers?) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 14),
          children: [
            for (final (index, offer) in offers.indexed)
              _Offer(offer, count, isBest: index == 0),
            const Divider(),
            const ToggleRow(
              Settings.askQuality,
              'Ask each time',
              icon: Icons.question_answer_rounded,
              subtitle: 'Otherwise the one in Settings, Downloads is used',
            ),
          ],
        ),
        _ => const Padding(
          padding: EdgeInsets.fromLTRB(24, 16, 24, 36),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 14,
            children: [
              SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              Flexible(child: Text('Looking at what the site has')),
            ],
          ),
        ),
      },
    );
  }
}

class _Offer extends ConsumerStatefulWidget {
  const _Offer(this.offer, this.count, {required this.isBest});

  final VideoOffer offer;
  final int count;
  final bool isBest;

  @override
  ConsumerState<_Offer> createState() => _OfferState();
}

class _OfferState extends ConsumerState<_Offer> {
  late final Future<int?> _size = ref
      .read(downloadServiceProvider)
      .sizeOf(widget.offer)
      .onError<Object>((_, _) => null);

  @override
  Widget build(BuildContext context) {
    final label = widget.offer.stream.label;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: const Icon(Icons.download_rounded),
      title: Text(label),
      subtitle: FutureBuilder(
        future: _size,
        builder: (context, size) => switch ((size.data, widget.isBest)) {
          (final bytes?, _) => Text(
            'About ${formatBytes(bytes)}${widget.count > 1 ? ' each' : ''}',
          ),
          (_, true) => const Text('The best there is'),
          _ => const SizedBox.shrink(),
        },
      ),
      onTap: () => Navigator.pop(context, label),
    );
  }
}
