import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/preferences/preferences.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/progress_sync.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';

Future<void> showSignIn(BuildContext context, Tracker tracker) async {
  final name = await showFloatingSheet<String>(
    context,
    title: 'Connect ${tracker.name}',
    builder: (_) => _SignIn(tracker),
  );
  if (name != null && context.mounted) showMessage(context, 'Welcome, $name');
}

/// AniList shows a code once the person has agreed, and they paste it here.
/// Unlike a link back to the app, that works the same on every system.
class _SignIn extends ConsumerStatefulWidget {
  const _SignIn(this.tracker);

  final Tracker tracker;

  @override
  ConsumerState<_SignIn> createState() => _SignInState();
}

class _SignInState extends ConsumerState<_SignIn> {
  final _code = TextEditingController();
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      setState(() => _error = 'There is nothing to paste yet.');
      return;
    }
    _code.text = text;
    await _connect();
  }

  Future<void> _connect() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final provider = signInProvider(widget.tracker.id);
    try {
      await ref.read(provider.notifier).signIn(_code.text);
      ref.read(progressSyncProvider).send().ignore();
      HapticFeedback.mediumImpact().ignore();
      if (mounted) {
        Navigator.pop(context, ref.read(provider).value?.account.name);
      }
    } on TrackerException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final clientId = ref.watch(clientIdProvider);
    if (clientId.isEmpty) return const _ClientIdForm();
    final name = widget.tracker.name;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Step(1, 'Allow Hoshi to use your list. $name then shows a code.'),
          FilledButton.icon(
            onPressed: () => launchUrl(
              widget.tracker.signInUrl(clientId),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 20),
            label: Text('Open $name'),
          ),
          const SizedBox(height: 22),
          const _Step(2, 'Copy the code and bring it here.'),
          TextField(
            controller: _code,
            enabled: !_busy,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => _connect(),
            decoration: InputDecoration(
              hintText: 'Code',
              errorText: _error,
              errorMaxLines: 3,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : _paste,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Icon(Icons.content_paste_rounded, size: 20),
            label: Text(_busy ? 'Connecting' : 'Paste and connect'),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: colors.secondaryContainer,
            child: Text(
              '$number',
              style: TextStyle(
                color: colors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

/// Shown when the app was built without a client ID; see the README.
class _ClientIdForm extends ConsumerStatefulWidget {
  const _ClientIdForm();

  @override
  ConsumerState<_ClientIdForm> createState() => _ClientIdFormState();
}

class _ClientIdFormState extends ConsumerState<_ClientIdForm> {
  static const _redirect = 'https://anilist.co/api/v2/oauth/pin';

  final _id = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  void _save() {
    final id = _id.text.trim();
    if (int.tryParse(id) == null) {
      setState(() => _error = 'The client ID is a number.');
      return;
    }
    ref
        .read(preferencesProvider.notifier)
        .update((p) => p.copyWith(anilistClientId: id));
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'This copy of Hoshi is not registered with AniList yet. That is '
          'free and needed only once.',
        ),
        const SizedBox(height: 18),
        const _Step(
          1,
          'Choose “Create New Client” at AniList and name it Hoshi.',
        ),
        FilledButton.icon(
          onPressed: () => launchUrl(
            Uri.parse('https://anilist.co/settings/developer'),
            mode: LaunchMode.externalApplication,
          ),
          icon: const Icon(Icons.open_in_new_rounded, size: 20),
          label: const Text('Open developer settings'),
        ),
        const SizedBox(height: 22),
        const _Step(2, 'Use this as its Redirect URL.'),
        OutlinedButton.icon(
          onPressed: () async {
            await Clipboard.setData(const ClipboardData(text: _redirect));
            if (context.mounted) showMessage(context, 'Copied');
          },
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: const Text(
            _redirect,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 22),
        const _Step(3, 'Enter the client ID it gives you.'),
        TextField(
          controller: _id,
          keyboardType: TextInputType.number,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(hintText: 'Client ID', errorText: _error),
        ),
        const SizedBox(height: 12),
        FilledButton.tonal(onPressed: _save, child: const Text('Continue')),
      ],
    ),
  );
}
