import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/format.dart';
import '../../core/widgets/part_bar.dart';

/// How far somebody is, next to how much is out and how much there will be.
@immutable
class ReleaseProgress {
  ReleaseProgress(this.media, this.done, {DateTime? now})
    : out = media.releasedAt(now ?? DateTime.now()),
      last = media.lastAt(now ?? DateTime.now()),
      isOut = media.isOutAt(now ?? DateTime.now());

  final CatalogMedia media;

  /// Episodes or chapters finished.
  final int done;

  /// Null when nobody says.
  final int? out;

  /// The highest number that can be set. Null when there is no known limit.
  final int? last;

  /// Whether the title can be completed.
  final bool isOut;

  int? get total => media.unitCount;

  /// More is to come, so that what is out differs from what there will be.
  bool get isPartlyOut => out != null && out != total;

  /// Set to something that is not out yet.
  bool get isAhead => last != null && done > last!;

  /// What the bars are measured by.
  int? get _whole => total ?? out;
  double get donePart => _part(done);
  double get outPart => isPartlyOut ? _part(out!) : 0;
  double _part(int count) =>
      _whole == null || _whole == 0 ? 0 : (count / _whole!).clamp(0.0, 1.0);
  bool get hasBar => (_whole ?? 0) > 0;

  bool get _anime => media.type == MediaType.anime;
  String get doneLabel => _anime ? 'Watched' : 'Read';

  /// Read aloud, and told where there is no room for labels.
  String get description => [
    '$done ${doneLabel.toLowerCase()}',
    if (isPartlyOut) '$out out so far',
    if (total != null) '$total in all',
  ].join(', ');

  /// "10 / 12 / 13": finished, out so far and in all, in the colours that
  /// [ReleaseFigures] explains. Drawn on something dark.
  TextSpan badge(ColorScheme colors) => TextSpan(
    children: [
      if (total == null && !isPartlyOut)
        TextSpan(text: '${_anime ? 'Ep.' : 'Ch.'} $done')
      else ...[
        TextSpan(
          text: '$done',
          style: TextStyle(color: onDark(colors)),
        ),
        if (isPartlyOut) TextSpan(text: ' / $out'),
        TextSpan(
          text: ' / ${total ?? '?'}',
          style: isPartlyOut ? const TextStyle(color: Color(0xB3FFFFFF)) : null,
        ),
      ],
    ],
  );

  /// The accent, light enough to read on black in every theme.
  static Color onDark(ColorScheme colors) =>
      colors.brightness == Brightness.dark
      ? colors.primary
      : Color.lerp(colors.primary, Colors.white, .45)!;

  /// "Episode 13 comes in 2 days, tomorrow at 18:00", or null.
  String? nextLine(BuildContext context) {
    final next = media.next;
    if (next == null || !next.airsAt.isAfter(DateTime.now())) return null;
    final unit = _anime ? 'Episode' : 'Chapter';
    return '$unit ${next.number} comes ${formatUntil(next.airsAt)}, '
        '${formatMoment(context, next.airsAt)}';
  }
}

/// The numbers of a [ReleaseProgress] with what they mean, over a bar.
class ReleaseFigures extends StatelessWidget {
  const ReleaseFigures(this.progress, {super.key});

  final ReleaseProgress progress;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ReleaseProgress(:done, :out, :total, :isPartlyOut) = progress;
    final soFar = Color.lerp(
      colors.surfaceContainerHighest,
      colors.onSurface,
      .5,
    )!;
    return Semantics(
      label: progress.description,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Figure('$done', progress.doneLabel, colors.primary),
              if (isPartlyOut) _Figure('$out', 'Out so far', soFar),
              _Figure(
                '${total ?? '?'}',
                'In all',
                colors.onSurface.withValues(alpha: .18),
              ),
            ],
          ),
          if (progress.hasBar) ...[
            const SizedBox(height: 10),
            PartBar(
              done: progress.donePart,
              soFar: progress.outPart,
              height: 8,
              soFarColor: soFar,
              background: colors.onSurface.withValues(alpha: .14),
            ),
          ],
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.number, this.label, this.color);

  final String number;
  final String label;

  /// Of its part of the bar.
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(number, style: theme.textTheme.titleLarge),
          Row(
            spacing: 6,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
