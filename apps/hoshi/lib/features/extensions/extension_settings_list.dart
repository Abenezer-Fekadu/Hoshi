import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating_sheet.dart';
import 'language_sheet.dart';
import 'playing_settings.dart';

/// Whether there is anything about [manifest] to set.
bool hasSettings(SourceManifest manifest) =>
    manifest.settings.isNotEmpty ||
    manifest.languages.length > 1 ||
    hasPlaying(manifest);

/// The settings of one extension, over the page that shows its titles.
Future<void> showExtensionSettings(
  BuildContext context,
  InstalledExtension extension,
) => showFloatingSheet<void>(
  context,
  title: 'Settings',
  subtitle: 'Of ${extension.manifest.name}',
  icon: Icons.tune_rounded,
  builder: (_) => SingleChildScrollView(
    padding: const EdgeInsets.only(bottom: 16),
    child: ExtensionSettingsList(extension.id),
  ),
);

/// Draws what the manifest of an extension declares, and nothing that it does
/// not. Each choice counts at once.
class ExtensionSettingsList extends ConsumerWidget {
  const ExtensionSettingsList(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final extension = ref.watch(installedExtensionProvider(id)).value;
    if (extension == null) return const SizedBox.shrink();
    final manifest = extension.manifest;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (manifest.languages.length > 1)
          ListTile(
            title: const Text('Language to use'),
            subtitle: Text(
              '${languageName(extension.language!)}, one of '
              '${manifest.languages.length}',
            ),
            trailing: const Icon(Icons.expand_more_rounded),
            onTap: () => chooseExtensionLanguage(context, ref, extension),
          ),
        for (final setting in manifest.settings)
          _row(context, ref, extension, setting),
        if (hasPlaying(manifest)) PlayingSettings(manifest),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    WidgetRef ref,
    InstalledExtension extension,
    SourceSetting setting,
  ) {
    final value = extension.settings[setting.key] ?? setting.defaultValue;
    final about = setting.description;
    Future<void> save(String value) =>
        ref.read(extensionServiceProvider).saveSettings(extension.id, {
          ...extension.settings,
          setting.key: value,
        });

    if (setting.type == SettingType.toggle) {
      return SwitchListTile(
        title: Text(setting.title),
        subtitle: about == null ? null : Text(about),
        value: value == 'true',
        onChanged: (on) => save('$on'),
      );
    }
    final isChoice = setting.type == SettingType.select;
    final shown = value.isEmpty
        ? 'Not set'
        : setting.isSecret
        ? '••••••••'
        : isChoice
        ? setting.options
                  .where((option) => option.value == value)
                  .firstOrNull
                  ?.label ??
              'Not set'
        : value;
    return ListTile(
      title: Text(setting.title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            shown,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (about != null) Text(about),
        ],
      ),
      trailing: Icon(isChoice ? Icons.expand_more_rounded : Icons.edit_rounded),
      onTap: () async {
        final chosen = isChoice
            ? await pickFromList(
                context,
                title: setting.title,
                icon: Icons.tune_rounded,
                hint: 'Find an option',
                names: {
                  for (final option in setting.options)
                    option.value: option.label,
                },
                current: value,
              )
            : await showFloatingSheet<String>(
                context,
                title: setting.title,
                icon: setting.isSecret ? Icons.key_rounded : Icons.edit_rounded,
                builder: (_) => _TextSetting(setting, value),
              );
        if (chosen != null && chosen != value) await save(chosen);
      },
    );
  }
}

/// Answers with what was typed.
class _TextSetting extends StatefulWidget {
  const _TextSetting(this.setting, this.value);

  final SourceSetting setting;
  final String value;

  @override
  State<_TextSetting> createState() => _TextSettingState();
}

class _TextSettingState extends State<_TextSetting> {
  late final _text = TextEditingController(text: widget.value);
  final _form = GlobalKey<FormState>();
  late var _isHidden = widget.setting.isSecret;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, _text.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final setting = widget.setting;
    return SheetBody(
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context, setting.defaultValue),
          child: Text(setting.defaultValue.isEmpty ? 'Clear' : 'Use default'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
      child: Form(
        key: _form,
        child: TextFormField(
          controller: _text,
          autofocus: true,
          autocorrect: false,
          enableSuggestions: !setting.isSecret,
          obscureText: _isHidden,
          keyboardType: setting.type == SettingType.url
              ? TextInputType.url
              : null,
          validator: (text) => setting.validate(text?.trim() ?? ''),
          onFieldSubmitted: (_) => _save(),
          decoration: InputDecoration(
            helperText: setting.description,
            helperMaxLines: 4,
            suffixIcon: setting.isSecret
                ? IconButton(
                    tooltip: _isHidden ? 'Show' : 'Hide',
                    icon: Icon(
                      _isHidden
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                    ),
                    onPressed: () => setState(() => _isHidden = !_isHidden),
                  )
                : null,
          ),
        ),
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
