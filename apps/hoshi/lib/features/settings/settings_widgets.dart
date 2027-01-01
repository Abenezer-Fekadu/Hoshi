import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/card_style.dart';
import '../../app/theme.dart';
import '../../core/haptics.dart';
import '../../core/preferences/preferences.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/fold.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../about/help.dart';

/// A page of settings with a way back.
class SettingsScaffold extends StatefulWidget {
  const SettingsScaffold({
    super.key,
    required this.title,
    required this.children,
    this.help,
  }) : parts = null;

  /// With a switch at the top, so that what belongs together is in one place
  /// and still fits on a screen or two.
  const SettingsScaffold.parts({
    super.key,
    required this.title,
    required Map<String, List<Widget>> this.parts,
    this.help,
  }) : children = const [];

  final String title;
  final List<Widget> children;
  final Map<String, List<Widget>>? parts;

  /// The part of the guide that says more.
  final HelpTopic? help;

  @override
  State<SettingsScaffold> createState() => _SettingsScaffoldState();
}

class _SettingsScaffoldState extends State<SettingsScaffold> {
  String? _chosen;
  final _sections = <String, SectionMemory>{};

  @override
  Widget build(BuildContext context) {
    final SettingsScaffold(:title, :help, :parts, :children) = widget;
    final part = _chosen ?? parts?.keys.first ?? '';
    return Scaffold(
      body: PageColumn(
        child: SingleChildScrollView(
          child: Column(
            children: [
              PageHeader(
                title: title,
                back: true,
                trailing: help == null ? null : HelpButton(help),
              ),
              if (parts != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: gutter),
                  child: PillSwitch(
                    options: {for (final name in parts.keys) name: name},
                    optionWidth: 132,
                    value: part,
                    onChanged: (name) => setState(() => _chosen = name),
                  ),
                ),
              Entrance(
                // Each comes in as a page of its own.
                key: ValueKey(part),
                child: FoldingSections(
                  _sections[part] ??= SectionMemory('$title $part'),
                  child: SettingsPart(parts?[part] ?? children),
                ),
              ),
              const BottomClearance(),
            ],
          ),
        ),
      ),
    );
  }
}

/// What is in one part of a page, when it needs a widget of its own.
class SettingsPart extends StatelessWidget {
  const SettingsPart(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
}

/// The sign of a row: what it is about, before anybody reads a word.
class RowIcon extends StatelessWidget {
  const RowIcon(this.icon, {super.key, this.danger = false});

  final IconData icon;

  /// For what cannot be taken back.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: danger
            ? colors.error.withValues(alpha: .14)
            : colors.secondaryContainer,
        borderRadius: context.corner(12),
      ),
      child: Icon(
        icon,
        size: 20,
        color: danger ? colors.error : colors.primary,
      ),
    );
  }
}

/// The sections of a part of a page, of which the first begins open.
class SectionMemory {
  SectionMemory(this.name);

  final String name;
  String? first;
}

/// Makes the sections under it open and close with a tap, so that a page is
/// no longer than what somebody is looking for.
class FoldingSections extends InheritedWidget {
  const FoldingSections(this.memory, {super.key, required super.child});

  final SectionMemory memory;

  @override
  bool updateShouldNotify(FoldingSections old) => memory != old.memory;
}

/// Rows that belong together, with lines between them.
class SettingsSection extends ConsumerStatefulWidget {
  const SettingsSection(
    this.title,
    this.children, {
    super.key,
    this.icon,
    this.note,
    this.noteShows = false,
  });

  final String? title;
  final List<Widget> children;

  /// Its sign while it is closed. Without one it is that of the first row.
  final IconData? icon;

  IconData? get sign =>
      icon ??
      children
          .map(
            (row) => switch (row) {
              ToggleRow(:final icon) ||
              PillRow(:final icon) ||
              PercentRow(:final icon) ||
              LinkRow(:final icon) => icon,
              ControlRow(:final icon) => icon,
              _ => null,
            },
          )
          .nonNulls
          .firstOrNull;

  /// More about the rows. Folded away behind a button next to the title, so
  /// that only those read it who want to know.
  final String? note;

  /// Whether the [note] is always there, for what everybody should know.
  final bool noteShows;

  @override
  ConsumerState<SettingsSection> createState() => _SettingsSectionState();
}

class _SettingsSectionState extends ConsumerState<SettingsSection> {
  /// Whether the note is.
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final SettingsSection(:title, :note, :children) = widget;
    final colors = Theme.of(context).colorScheme;
    final folds = note != null && title != null && !widget.noteShows;
    final inside =
        title != null &&
        context.dependOnInheritedWidgetOfExactType<FoldingSections>() != null;
    final text = note == null
        ? null
        : Padding(
            padding: inside
                ? const EdgeInsets.symmetric(horizontal: 18)
                : const EdgeInsets.fromLTRB(gutter + 16, 10, gutter + 16, 0),
            child: Text(
              note,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          );
    final button = !folds
        ? null
        : IconButton(
            // No higher than the title, so that all are as far apart.
            style: IconButton.styleFrom(
              minimumSize: const Size(40, 28),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            tooltip: _open ? 'Less' : 'More about this',
            isSelected: _open,
            onPressed: () => setState(() => _open = !_open),
            icon: const Icon(Icons.info_outline_rounded, size: 20),
            selectedIcon: const Icon(Icons.info_rounded, size: 20),
          );
    final sections = context
        .dependOnInheritedWidgetOfExactType<FoldingSections>()
        ?.memory;
    if (title != null && sections != null) {
      return _folding(title, sections, button, text, folds: folds);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title == null)
          const SizedBox(height: 12)
        else
          SectionTitle(title, trailing: button),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: gutter),
          child: Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _rows,
            ),
          ),
        ),
        if (text != null)
          Resizing(
            alignment: Alignment.topCenter,
            child: !folds || _open
                ? text
                : const SizedBox(width: double.infinity),
          ),
      ],
    );
  }

  List<Widget> get _rows => [
    for (final (index, child) in widget.children.indexed) ...[
      if (index > 0) const Divider(),
      child,
    ],
  ];

  /// A card with the title in it, and the rows once it is open.
  Widget _folding(
    String title,
    SectionMemory sections,
    Widget? button,
    Widget? note, {
    required bool folds,
  }) {
    sections.first ??= title;
    final id = '${sections.name} $title'.replaceAll(',', '');
    final open = isFoldOpen(ref, id, startsOpen: sections.first == title);
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 12, gutter, 0),
      child: Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: open,
              child: InkWell(
                onTap: () => toggleFold(ref, id),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
                  child: Row(
                    spacing: 6,
                    children: [
                      if (widget.sign case final sign? when !open)
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: RowIcon(sign),
                        )
                      else
                        const SizedBox(height: 36),
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (open) ?button,
                      FoldArrow(open: open),
                    ],
                  ),
                ),
              ),
            ),
            Resizing(
              alignment: Alignment.topCenter,
              child: !open
                  ? const SizedBox(width: double.infinity)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (note != null && (!folds || _open))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: note,
                          ),
                        const Divider(),
                        ..._rows,
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class ToggleRow extends ConsumerWidget {
  const ToggleRow(
    this.toggle,
    this.title, {
    super.key,
    required this.icon,
    this.subtitle,
  });

  final Toggle toggle;
  final String title;
  final IconData icon;
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SwitchListTile(
    secondary: RowIcon(icon),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    value: ref.setting(toggle),
    onChanged: (value) {
      Haptics.choose();
      ref.change(toggle, value);
    },
  );
}

/// One of a few short options, all of them in view.
class PillRow<T extends Object> extends ConsumerWidget {
  const PillRow(
    this.choice,
    this.title,
    this.options, {
    super.key,
    required this.icon,
    this.width = 84,
  });

  final Setting<T> choice;
  final String title;
  final IconData icon;
  final Map<T, String> options;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ControlRow(
    title: title,
    icon: icon,
    child: PillSwitch(
      options: options,
      optionWidth: width,
      value: ref.setting(choice),
      onChanged: (value) => ref.change(choice, value),
    ),
  );
}

/// A share of something, on a line from less to more.
class PercentRow extends ConsumerWidget {
  const PercentRow(this.setting, this.title, {super.key, required this.icon});

  final NumberSetting setting;
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.setting(setting);
    final options = setting.options;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        children: [
          Row(
            children: [
              RowIcon(icon),
              const SizedBox(width: 16),
              Expanded(child: Text(title, style: theme.textTheme.bodyLarge)),
              Text(
                '${(value * 100).round()}%',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          Slider(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            value: options.indexOf(value).toDouble(),
            max: options.length - 1,
            divisions: options.length - 1,
            semanticFormatterCallback: (at) =>
                '${(options[at.round()] * 100).round()}%',
            onChanged: (at) => ref.change(setting, options[at.round()]),
          ),
        ],
      ),
    );
  }
}

/// One of a few options that a picture explains best.
class PictureCard extends StatelessWidget {
  const PictureCard({
    super.key,
    required this.picture,
    required this.label,
    required this.selected,
    required this.onTap,
    this.height = 112,
  });

  final Widget Function(Color color) picture;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Pressable(
      onTap: onTap,
      selected: selected,
      radius: 18,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.standard),
        curve: Motion.settle,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? colors.primary : colors.surfaceContainerHighest,
          borderRadius: context.corner(18),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            picture(selected ? colors.onPrimary : colors.onSurfaceVariant),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                height: 1.15,
                color: selected ? colors.onPrimary : colors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// [PictureCard]s next to each other, and a sentence about the chosen one.
class PictureChoice<T extends Enum> extends StatelessWidget {
  const PictureChoice({
    super.key,
    required this.options,
    required this.value,
    required this.label,
    required this.description,
    required this.picture,
    required this.onChanged,
  });

  final List<T> options;
  final T value;
  final String Function(T option) label;
  final String Function(T option) description;
  final Widget Function(T option, Color color) picture;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
    child: Column(
      spacing: 12,
      children: [
        Row(
          spacing: 8,
          children: [
            for (final option in options)
              Expanded(
                child: PictureCard(
                  picture: (color) => picture(option, color),
                  label: label(option),
                  selected: option == value,
                  onTap: () => onChanged(option),
                ),
              ),
          ],
        ),
        Text(
          description(value),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}

/// A title with a control beside it, or below it when space is short.
class ControlRow extends StatelessWidget {
  const ControlRow({
    super.key,
    required this.title,
    required this.child,
    this.icon,
  });

  final String title;
  final IconData? icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 10,
        spacing: 16,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              if (icon != null) RowIcon(icon!),
              Flexible(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ],
          ),
          child,
        ],
      ),
    ),
  );
}

/// Opens something else.
class LinkRow extends StatelessWidget {
  const LinkRow(
    this.title, {
    super.key,
    required this.icon,
    required this.onTap,
    this.subtitle,
    this.trailing = Icons.chevron_right_rounded,
    this.danger = false,
  });

  final String title;
  final String? subtitle;
  final IconData icon;

  /// What tapping does, where that is not opening a page.
  final IconData? trailing;
  final bool danger;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: RowIcon(icon, danger: danger),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    trailing: trailing == null ? null : Icon(trailing),
    onTap: onTap,
  );
}

/// "1.5", but "2" and not "2.0".
String plainNumber(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';
