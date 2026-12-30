import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/downloads/download_service.dart' show fileNameOf;
import '../../core/downloads/downloads.dart';
import '../../core/downloads/other_app.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/message_view.dart';
import 'quality_sheet.dart';

/// Downloads with Hoshi or, for episodes, with the app the person chose.
/// [said] is shown once it begins.
Future<void> startDownloads(
  BuildContext context,
  WidgetRef ref,
  TitleKey key,
  MediaEntry entry,
  List<MediaUnit> units, {
  String? said,
}) async {
  final app = ref.read(preferencesProvider).get(Settings.downloadApp);
  final service = ref.read(downloadServiceProvider);
  if (units.isEmpty) return;
  String? quality;
  if (key.type == MediaType.anime &&
      ref.read(preferencesProvider).get(Settings.askQuality)) {
    quality = await showQualitySheet(context, key, entry, units);
    if (quality == null || !context.mounted) return;
  }
  if (app.isEmpty || key.type == MediaType.manga) {
    if (said != null) showMessage(context, said);
    return service.add(key, entry, units, quality: quality);
  }
  final unit = units.first;
  showMessage(
    context,
    units.length == 1
        ? 'Looking for the video'
        : 'Another app takes one at a time. Beginning with ${unit.title}',
  );
  String? problem;
  try {
    final stream = await service.linkTo((
      sourceId: key.sourceId,
      unitId: unit.id,
    ), quality: quality);
    final sent = await sendToApp(
      app,
      stream,
      name: fileNameOf('${entry.title} - ${unit.title}'),
    );
    if (!sent) problem = 'That app is no longer here. Choose another one.';
  } on Exception catch (error) {
    problem = errorMessage(error);
  }
  if (problem != null && context.mounted) showMessage(context, problem);
}
