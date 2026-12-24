import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/theme.dart';
import '../../core/sources/extension_service.dart';
import '../../core/widgets/message_view.dart';

/// "Anime and manga"
String typesLabel(SourceManifest manifest) {
  final text = manifest.types.map((type) => type.name).join(' and ');
  return text[0].toUpperCase() + text.substring(1);
}

class ExtensionBadge extends StatelessWidget {
  const ExtensionBadge(this.manifest, {super.key, this.size = 44});

  final SourceManifest manifest;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(size * .27),
      ),
      child: Text(
        (manifest.icon ?? manifest.name).characters.first,
        style: TextStyle(
          color: colors.primary,
          fontSize: size * .46,
          height: 1.1,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class ExtensionTile extends StatelessWidget {
  const ExtensionTile({
    super.key,
    required this.manifest,
    this.trailing,
    this.onTap,
    this.dimmed = false,
  });

  final SourceManifest manifest;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool dimmed;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: dimmed ? .55 : 1,
    child: Card(
      margin: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: ExtensionBadge(manifest),
        title: Text(manifest.name),
        titleTextStyle: Theme.of(context).textTheme.titleMedium,
        subtitle: Text(
          '${typesLabel(manifest)}, ${manifest.language == 'all' ? 'many languages' : manifest.language.toUpperCase()}, '
          'version ${manifest.version}',
        ),
        trailing: trailing,
        onTap: onTap,
      ),
    ),
  );
}

/// Installs or updates an extension and shows progress in place.
class InstallButton extends ConsumerStatefulWidget {
  const InstallButton({
    super.key,
    required this.listing,
    required this.repositoryUrl,
    required this.label,
    this.confirm = false,
  });

  final ExtensionListing listing;
  final String repositoryUrl;
  final String label;

  /// Show what the extension may do before installing it.
  final bool confirm;

  @override
  ConsumerState<InstallButton> createState() => _InstallButtonState();
}

class _InstallButtonState extends ConsumerState<InstallButton> {
  var _busy = false;

  Future<void> _install() async {
    final manifest = widget.listing.manifest;
    if (widget.confirm) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (_) => _InstallDialog(manifest),
      );
      if (accepted != true || !mounted) return;
    }
    setState(() => _busy = true);
    // The row holding this button goes away on success, so show the message
    // from the page around it.
    final page = Scaffold.of(context).context;
    String message;
    try {
      await ref
          .read(extensionServiceProvider)
          .install(widget.listing, widget.repositoryUrl);
      message = widget.confirm
          ? '${manifest.name} is installed'
          : '${manifest.name} is up to date';
    } on SourceException catch (error) {
      message = errorMessage(error);
    }
    if (page.mounted) showMessage(page, message);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => FilledButton.tonal(
    onPressed: _busy ? null : _install,
    child: _busy
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : Text(widget.label),
  );
}

class _InstallDialog extends StatelessWidget {
  const _InstallDialog(this.manifest);

  final SourceManifest manifest;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Install ${manifest.name}?'),
    content: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          if (manifest.description != null) Text(manifest.description!),
          HostList(HostPolicy.forManifest(manifest, const {})),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Install'),
      ),
    ],
  );
}

/// Says which sites an extension can contact.
class HostList extends StatelessWidget {
  const HostList(this.policy, {super.key});

  final HostPolicy policy;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        Icons.shield_outlined,
        size: 20,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          policy.hosts.isEmpty
              ? 'It cannot contact any site.'
              : 'It can request pages only from ${policy.hosts.join(', ')}. '
                    'It cannot read your files or other extensions.',
        ),
      ),
    ],
  );
}
