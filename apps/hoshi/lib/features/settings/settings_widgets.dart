import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/card_style.dart';
import '../../app/theme.dart';
import '../../core/haptics.dart';
import '../../core/preferences/preferences.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../about/help.dart';

/// A page of settings with a way back.
class SettingsScaffold extends StatelessWidget {
  const SettingsScaffold({
    super.key,
    required this.title,
    required this.children,
    this.help,
  });

  final String title;
  final List<Widget> children;

  /// The part of the guide that says more.
  final HelpTopic? help;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PageColumn(
      child: SingleChildScrollView(
        child: Column(
          children: [
            PageHeader(
              title: title,
              back: true,
              trailing: help == null ? null : HelpButton(help!),
            ),
            ...children,
            const BottomClearance(),
          ],
        ),
      ),
    ),
  );
}

/// Rows that belong together, with lines between them.
class SettingsSection extends StatelessWidget {
  const SettingsSection(this.title, this.children, {super.key, this.note});

  final String? title;
  final List<Widget> children;

  /// A sentence below the rows.
  final String? note;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null) SectionTitle(title!) else const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: gutter),
        child: Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) const Divider(),
                child,
              ],
            ],
          ),
        ),
      ),
      if (note != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter + 16, 10, gutter + 16, 0),
          child: Text(
            note!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
    ],
  );
}

class ToggleRow extends ConsumerWidget {
  const ToggleRow(this.toggle, this.title, {super.key, this.subtitle});

  final Toggle toggle;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SwitchListTile(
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
    this.width = 84,
  });

  final Setting<T> choice;
  final String title;
  final Map<T, String> options;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ControlRow(
    title: title,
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
  const PercentRow(this.setting, this.title, {super.key});

  final NumberSetting setting;
  final String title;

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
  const ControlRow({super.key, required this.title, required this.child});

  final String title;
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
          Text(title, style: Theme.of(context).textTheme.bodyLarge),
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
    required this.onTap,
    this.subtitle,
    this.icon = Icons.chevron_right_rounded,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    trailing: icon == null ? null : Icon(icon),
    onTap: onTap,
  );
}

/// "1.5", but "2" and not "2.0".
String plainNumber(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';
