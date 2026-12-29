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
///
/// Saved once it closes: the page behind would otherwise go through thousands
/// of extensions at each switch.
Future<void> chooseLanguages(
  BuildContext context,
  WidgetRef ref,
  Map<String, int> offered,
) async {
  final before = ref.read(preferencesProvider).get(Settings.extensionLanguages);
  final chosen = idsIn(before);
  final save = ref.read(preferencesProvider.notifier).set;
  await showFloatingSheet<void>(
    context,
    title: 'Languages',
    subtitle: 'Extensions in others are not offered',
    icon: Icons.translate_rounded,
    builder: (_) => _Languages(offered, chosen),
  );
  final now = chosen.join(',');
  if (now != before) await save(Settings.extensionLanguages, now);
}

class _Languages extends StatefulWidget {
  const _Languages(this.offered, this.chosen);

  final Map<String, int> offered;

  /// Changes with each switch.
  final List<String> chosen;

  @override
  State<_Languages> createState() => _LanguagesState();
}

class _LanguagesState extends State<_Languages> {
  /// The chosen ones, that of the device, then those with the most extensions.
  /// It stays like this while the sheet is open, so that no row runs away.
  late final _codes = () {
    final offered = widget.offered;
    final chosen = widget.chosen;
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

  /// Says that something was switched, to the rows and not to the whole list.
  final _changed = ValueNotifier(0);

  @override
  void dispose() {
    _changed.dispose();
    super.dispose();
  }

  void _change(VoidCallback change) {
    change();
    _changed.value++;
  }

  @override
  Widget build(BuildContext context) {
    final chosen = widget.chosen;
    if (_codes.isEmpty) {
      return const MessageView(
        icon: Icons.translate_rounded,
        title: 'No languages yet',
        message: 'They are listed once you added a repository.',
      );
    }
    return _ShortList(
      codes: _codes,
      first: _TickRow(
        name: 'All languages',
        changes: _changed,
        isOn: () => chosen.isEmpty,
        onTap: () => _change(chosen.clear),
      ),
      itemBuilder: (code, name) => _TickRow(
        name: name,
        detail: switch (widget.offered[code]) {
          null => null,
          1 => '1 extension',
          final count => '$count extensions',
        },
        changes: _changed,
        isOn: () => chosen.contains(code),
        onTap: () => _change(
          () => chosen.contains(code) ? chosen.remove(code) : chosen.add(code),
        ),
      ),
    );
  }
}

/// A row to tick. Only the tick is drawn again, as there are many of these.
class _TickRow extends StatelessWidget {
  const _TickRow({
    required this.name,
    required this.changes,
    required this.isOn,
    required this.onTap,
    this.detail,
  });

  final String name;
  final String? detail;
  final Listenable changes;
  final bool Function() isOn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        title: Text(name),
        subtitle: detail == null ? null : Text(detail!),
        trailing: ListenableBuilder(
          listenable: changes,
          builder: (_, _) {
            final on = isOn();
            return Semantics(
              checked: on,
              child: Icon(
                on ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: on ? colors.primary : colors.outline,
              ),
            );
          },
        ),
        onTap: onTap,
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
    final rows = [
      if (_words.isEmpty) ?widget.first,
      if (shown.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text('Nothing with that name.', textAlign: TextAlign.center),
        ),
    ];
    Widget row(BuildContext context, int index) {
      if (index < rows.length) return rows[index];
      final place = index - rows.length;
      if (place < shown.length) {
        final code = shown[place];
        return KeyedSubtree(
          key: ValueKey(code),
          child: widget.itemBuilder(code, _name(code)),
        );
      }
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        leading: const Icon(Icons.expand_more_rounded),
        title: Text('Show ${codes.length - _few} more'),
        onTap: () => setState(() => _all = true),
      );
    }

    final list = ListView.builder(
      // Only a short list may say how high it is. That means building it all,
      // and each language in letters of its own takes time.
      shrinkWrap: !isLong,
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: rows.length + shown.length + (short ? 1 : 0),
      itemBuilder: row,
    );
    if (!isLong) return list;
    return ConstrainedBox(
      // The same while somebody types, so that the sheet does not jump.
      constraints: const BoxConstraints(maxHeight: 490),
      child: Column(
        children: [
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
          Expanded(child: list),
        ],
      ),
    );
  }
}
