import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/preferences/preferences.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';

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

/// [languages] with those in [mine] at the beginning.
List<String> mineFirst(List<String> languages, List<String> mine) => [
  for (final code in languages)
    if (mine.contains(code)) code,
  for (final code in languages)
    if (!mine.contains(code)) code,
];

/// Lets the person switch on the languages they want extensions in. [offered]
/// are those that there are extensions for.
Future<void> chooseLanguages(BuildContext context, List<String> offered) =>
    showFloatingSheet<void>(
      context,
      title: 'Languages',
      subtitle: 'Extensions in others are not offered',
      icon: Icons.translate_rounded,
      builder: (_) => _Languages(offered),
    );

class _Languages extends ConsumerWidget {
  const _Languages(this.offered);

  final List<String> offered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = idsIn(ref.setting(Settings.extensionLanguages));
    void save(Iterable<String> codes) =>
        ref.change(Settings.extensionLanguages, codes.join(',')).ignore();
    final codes = {...chosen, ...offered}.toList()
      ..sort((a, b) => languageName(a).compareTo(languageName(b)));
    if (codes.isEmpty) {
      return const MessageView(
        icon: Icons.translate_rounded,
        title: 'No languages yet',
        message: 'They are listed once you added a repository.',
      );
    }
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      children: [
        SwitchListTile(
          title: const Text('All languages'),
          value: chosen.isEmpty,
          // Something has to be chosen for this to go off.
          onChanged: chosen.isEmpty ? null : (_) => save(const []),
        ),
        for (final code in codes)
          SwitchListTile(
            title: Text(languageName(code)),
            value: chosen.contains(code),
            onChanged: (on) => save([
              for (final other in chosen)
                if (other != code) other,
              if (on) code,
            ]),
          ),
      ],
    );
  }
}
