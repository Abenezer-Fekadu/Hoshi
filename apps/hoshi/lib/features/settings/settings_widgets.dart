import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/preferences/preferences.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/page_header.dart';

/// A page of settings with a way back.
class SettingsScaffold extends StatelessWidget {
  const SettingsScaffold({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PageColumn(
      child: SingleChildScrollView(
        child: Column(
          children: [
            PageHeader(title: title, back: true),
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
    onChanged: (value) => ref.change(toggle, value),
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

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// "1.5", but "2" and not "2.0".
String plainNumber(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';
