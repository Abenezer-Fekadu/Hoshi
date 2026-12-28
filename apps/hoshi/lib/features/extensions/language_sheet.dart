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
}) => pickFromList(
  context,
  title: title,
  icon: Icons.translate_rounded,
  hint: 'Find a language',
  names: {
    for (final code in languages) code: names[code] ?? languageName(code),
  },
  current: current,
);

/// Asks for one of [names], which has what each key is called. Null when
/// nothing was chosen.
Future<String?> pickFromList(
  BuildContext context, {
  required String title,
  required IconData icon,

  /// For the search, which there is once the list is long.
  required String hint,
  required Map<String, String> names,
  required String? current,
}) => showFloatingSheet<String>(
  context,
  title: title,
  icon: icon,
  builder: (context) => _ShortList(
    codes: names.keys.toList(),
    names: names,
    hint: hint,
    itemBuilder: (code, name) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      title: Text(name),
      trailing: code == current ? const Icon(Icons.check_rounded) : null,
      selected: code == current,
      onTap: () => Navigator.pop(context, code),
    ),
  ),
);

/// [languages] with those in [mine] at the beginning.
List<String> mineFirst(List<String> languages, List<String> mine) => [
  for (final code in languages)
    if (mine.contains(code)) code,
  for (final code in languages)
    if (!mine.contains(code)) code,
];

/// "English, Français and 8 more"
String fewLanguages(List<String> codes) => codes.length <= 3
    ? codes.map(languageName).join(', ')
    : '${codes.take(2).map(languageName).join(', ')} '
          'and ${codes.length - 2} more';

/// Lets the person switch on the languages they want extensions in. [offered]
/// has how many extensions there are for each.
Future<void> chooseLanguages(BuildContext context, Map<String, int> offered) =>
    showFloatingSheet<void>(
      context,
      title: 'Languages',
      subtitle: 'Extensions in others are not offered',
      icon: Icons.translate_rounded,
      builder: (_) => _Languages(offered),
    );

class _Languages extends ConsumerStatefulWidget {
  const _Languages(this.offered);

  final Map<String, int> offered;

  @override
  ConsumerState<_Languages> createState() => _LanguagesState();
}

class _LanguagesState extends ConsumerState<_Languages> {
  /// The chosen ones, that of the device, then those with the most extensions.
  /// It stays like this while the sheet is open, so that no row runs away.
  late final _codes = () {
    final offered = widget.offered;
    final chosen = idsIn(
      ref.read(preferencesProvider).get(Settings.extensionLanguages),
    );
    final own = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final others = offered.keys.where((code) => !chosen.contains(code)).toList()
      ..sort((a, b) {
        if ((a == own) != (b == own)) return a == own ? -1 : 1;
        final byCount = offered[b]!.compareTo(offered[a]!);
        return byCount != 0
            ? byCount
            : languageName(a).compareTo(languageName(b));
      });
    return [...chosen, ...others];
  }();

  @override
  Widget build(BuildContext context) {
    final chosen = idsIn(ref.setting(Settings.extensionLanguages));
    void save(Iterable<String> codes) =>
        ref.change(Settings.extensionLanguages, codes.join(',')).ignore();
    if (_codes.isEmpty) {
      return const MessageView(
        icon: Icons.translate_rounded,
        title: 'No languages yet',
        message: 'They are listed once you added a repository.',
      );
    }
    return _ShortList(
      codes: _codes,
      first: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        title: const Text('All languages'),
        value: chosen.isEmpty,
        // Something has to be chosen for this to go off.
        onChanged: chosen.isEmpty ? null : (_) => save(const []),
      ),
      itemBuilder: (code, name) => SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        title: Text(name),
        subtitle: switch (widget.offered[code]) {
          null => null,
          1 => const Text('1 extension'),
          final count => Text('$count extensions'),
        },
        value: chosen.contains(code),
        onChanged: (on) => save([
          for (final other in chosen)
            if (other != code) other,
          if (on) code,
        ]),
      ),
    );
  }
}

/// The first of [codes]. The others are a tap or a few letters away, as there
/// can be more than fifty.
class _ShortList extends StatefulWidget {
  const _ShortList({
    required this.codes,
    required this.itemBuilder,
    this.names = const {},
    this.hint = 'Find a language',
    this.first,
  });

  final List<String> codes;
  final Map<String, String> names;
  final String hint;
  final Widget Function(String code, String name) itemBuilder;

  /// Comes before them, unless somebody searches.
  final Widget? first;

  @override
  State<_ShortList> createState() => _ShortListState();
}

class _ShortListState extends State<_ShortList> {
  static const _few = 5;

  var _words = '';
  var _all = false;

  String _name(String code) => widget.names[code] ?? languageName(code);

  @override
  Widget build(BuildContext context) {
    final codes = widget.codes;
    // One or two more would not be worth a button.
    final isLong = codes.length > _few + 2;
    final fitting = _words.isEmpty
        ? codes
        : [
            for (final code in codes)
              if (code == _words || _name(code).toLowerCase().contains(_words))
                code,
          ];
    final short = isLong && !_all && _words.isEmpty;
    final shown = short ? codes.sublist(0, _few) : fitting;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isLong)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: TextField(
              autocorrect: false,
              decoration: InputDecoration(
                hintText: widget.hint,
                prefixIcon: const Icon(Icons.search_rounded),
              ),
              onChanged: (text) =>
                  setState(() => _words = text.trim().toLowerCase()),
            ),
          ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 12),
            children: [
              if (_words.isEmpty) ?widget.first,
              for (final code in shown) widget.itemBuilder(code, _name(code)),
              if (short)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  leading: const Icon(Icons.expand_more_rounded),
                  title: Text('Show ${codes.length - _few} more'),
                  onTap: () => setState(() => _all = true),
                ),
              if (shown.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Nothing with that name.',
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
