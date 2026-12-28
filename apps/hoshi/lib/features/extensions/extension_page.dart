import 'package:extension_engine/extension_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import 'extension_providers.dart';
import 'extension_updates.dart';
import 'extension_widgets.dart';
import 'language_sheet.dart';

/// One installed extension: what it is, its settings, and how to remove it.
class ExtensionPage extends ConsumerWidget {
  const ExtensionPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: () => context.go(Routes.extensions)),
    ),
    body: AsyncView(
      value: ref.watch(installedExtensionProvider(id)),
      data: (extension) => extension == null
          ? const MessageView(
              icon: Icons.extension_off_outlined,
              title: 'This extension is not installed',
            )
          : _content(context, ref, extension),
    ),
  );

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    InstalledExtension extension,
  ) {
    final theme = Theme.of(context);
    final manifest = extension.manifest;
    final service = ref.read(extensionServiceProvider);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        gutter,
        0,
        gutter,
        BottomClearance.of(context),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 20,
            children: [
              Row(
                children: [
                  ExtensionBadge(manifest, size: 64),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          manifest.name,
                          style: theme.textTheme.headlineSmall,
                        ),
                        if (manifest.rating case final rating?
                            when rating != ContentRating.everyone)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: RatingMark(rating),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (ref.watch(availableUpdatesProvider)[id] case final update?)
                Card(
                  color: theme.colorScheme.primaryContainer,
                  child: ListTile(
                    textColor: theme.colorScheme.onPrimaryContainer,
                    title: Text('Version ${update.manifest.version} is here'),
                    subtitle: ref.watch(newUpdatesProvider).containsKey(id)
                        ? null
                        : Text('You kept version ${manifest.version}'),
                    trailing: FilledButton(
                      onPressed: () =>
                          showExtensionUpdate(context, extension, update),
                      child: const Text('See what changed'),
                    ),
                  ),
                ),
              if (manifest.description != null)
                Text(manifest.description!, style: theme.textTheme.bodyLarge),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: ExtensionFacts(
                    manifest,
                    repository:
                        (ref.watch(repositoriesProvider).value ?? const [])
                            .where((r) => r.url == extension.row.repositoryUrl)
                            .firstOrNull
                            ?.name,
                  ),
                ),
              ),
              HostList(HostPolicy.forManifest(manifest, extension.settings)),
              Card(
                child: SwitchListTile(
                  title: const Text('Use this extension'),
                  subtitle: const Text(
                    'Look for titles here. What you already opened keeps working',
                  ),
                  value: extension.enabled,
                  onChanged: (value) => service.setEnabled(id, value),
                ),
              ),
              Card(child: _PrivateSwitch(id)),
              if (manifest.languages.length > 1)
                Card(
                  child: ListTile(
                    title: const Text('Language to use'),
                    subtitle: Text(
                      '${languageName(extension.language!)}, one of '
                      '${manifest.languages.length}',
                    ),
                    trailing: const Icon(Icons.expand_more_rounded),
                    onTap: () =>
                        chooseExtensionLanguage(context, ref, extension),
                  ),
                ),
              if (manifest.settings.isNotEmpty)
                _SettingsForm(
                  // Start again from the saved values once they change.
                  key: ValueKey(extension.row),
                  extension: extension,
                ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                onPressed: () => _uninstall(context, service, manifest),
                child: const Text('Uninstall'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _uninstall(
    BuildContext context,
    ExtensionService service,
    SourceManifest manifest,
  ) async {
    final confirmed = await confirm(
      context,
      title: 'Uninstall ${manifest.name}?',
      message:
          'Its settings are removed. Titles in your library stay, and work '
          'again if you reinstall it.',
      action: 'Uninstall',
      icon: Icons.extension_off_rounded,
      danger: true,
    );
    if (!confirmed) return;
    if (context.mounted) context.go(Routes.extensions);
    await service.uninstall(id);
  }
}

/// Incognito mode for one extension.
class _PrivateSwitch extends ConsumerWidget {
  const _PrivateSwitch(this.id);

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = idsIn(ref.setting(Settings.privateExtensions));
    return SwitchListTile(
      secondary: const Icon(Icons.visibility_off_rounded),
      title: const Text('Always incognito'),
      subtitle: const Text(
        'What you open here stays out of your history, your statistics and '
        'your lists',
      ),
      value: ids.contains(id),
      onChanged: (on) => ref.change(
        Settings.privateExtensions,
        [
          for (final other in ids)
            if (other != id) other,
          if (on) id,
        ].join(','),
      ),
    );
  }
}

/// Asks which language [extension] should use from now on.
Future<void> chooseExtensionLanguage(
  BuildContext context,
  WidgetRef ref,
  InstalledExtension extension,
) async {
  final service = ref.read(extensionServiceProvider);
  final chosen = await pickLanguage(
    context,
    title: '${extension.manifest.name} in',
    // Those that the person reads come first.
    languages: mineFirst(
      extension.manifest.languages,
      idsIn(ref.read(preferencesProvider).get(Settings.extensionLanguages)),
    ),
    current: extension.language,
  );
  if (chosen == null || chosen == extension.language) return;
  await service.setLanguage(extension, chosen);
}

/// Draws whatever settings the extension's manifest declares.
class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({super.key, required this.extension});

  final InstalledExtension extension;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  late final _saved = widget.extension.settings;
  late final _values = {..._saved};
  final _form = GlobalKey<FormState>();

  /// Secrets that are readable for now.
  final _shown = <String>{};

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await ref
        .read(extensionServiceProvider)
        .saveSettings(widget.extension.id, _values);
    if (mounted) showMessage(context, 'Settings saved');
  }

  void _set(String key, String value) => setState(() => _values[key] = value);

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        Text('Settings', style: Theme.of(context).textTheme.titleLarge),
        for (final setting in widget.extension.manifest.settings)
          _field(setting),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            onPressed: mapEquals(_saved, _values) ? null : _save,
            child: const Text('Save settings'),
          ),
        ),
      ],
    ),
  );

  Widget _field(SourceSetting setting) {
    final value = _values[setting.key] ?? setting.defaultValue;
    final shown = _shown.contains(setting.key);
    final decoration = InputDecoration(
      suffixIcon: setting.isSecret
          ? IconButton(
              tooltip: shown ? 'Hide' : 'Show',
              icon: Icon(
                shown ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              ),
              onPressed: () => setState(
                () => shown
                    ? _shown.remove(setting.key)
                    : _shown.add(setting.key),
              ),
            )
          : null,
      labelText: setting.title,
      helperText: setting.description,
      helperMaxLines: 4,
    );
    return switch (setting.type) {
      SettingType.text || SettingType.url => TextFormField(
        initialValue: value,
        decoration: decoration,
        autocorrect: false,
        enableSuggestions: !setting.isSecret,
        obscureText: setting.isSecret && !_shown.contains(setting.key),
        keyboardType: setting.type == SettingType.url
            ? TextInputType.url
            : null,
        validator: (text) => setting.validate(text?.trim() ?? ''),
        onChanged: (text) => _set(setting.key, text.trim()),
      ),
      SettingType.select => DropdownButtonFormField<String>(
        initialValue: setting.validate(value) == null ? value : null,
        decoration: decoration,
        items: [
          for (final option in setting.options)
            DropdownMenuItem(value: option.value, child: Text(option.label)),
        ],
        onChanged: (choice) => _set(setting.key, choice!),
      ),
      SettingType.toggle => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(setting.title),
        subtitle: setting.description == null
            ? null
            : Text(setting.description!),
        value: value == 'true',
        onChanged: (on) => _set(setting.key, '$on'),
      ),
    };
  }
}
