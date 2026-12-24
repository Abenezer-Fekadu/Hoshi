import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/widgets/floating_sheet.dart';

/// Asks for one of [languages]. Null when nothing was chosen.
Future<String?> pickLanguage(
  BuildContext context, {
  required String title,
  required Iterable<String> languages,
  required String? current,

  /// Names for codes that are not languages.
  Map<String, String> names = const {},
}) => showFloatingSheet<String>(
  context,
  title: title,
  icon: Icons.translate_rounded,
  builder: (context) => ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.only(bottom: 12),
    children: [
      for (final code in languages)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: Text(names[code] ?? languageName(code)),
          trailing: code == current ? const Icon(Icons.check_rounded) : null,
          selected: code == current,
          onTap: () => Navigator.pop(context, code),
        ),
    ],
  ),
);
