import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/preferences/preferences.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/progress_sync.dart';
import '../../core/tracking/sign_in_return.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';

/// The app greets the person itself once they are in; see `shell.dart`.
Future<void> showSignIn(BuildContext context, Tracker tracker) =>
    showFloatingSheet<void>(
      context,
      title: 'Connect ${tracker.name}',
      subtitle: 'Your lists, wherever you watch and read',
      icon: Icons.favorite_rounded,
      builder: (_) => _SignIn(tracker),
    );

/// Sends the person to the tracker, where they say yes. The browser then
/// brings them back. Where it cannot, the tracker shows a code to paste here.
class _SignIn extends ConsumerStatefulWidget {
  const _SignIn(this.tracker);

  final Tracker tracker;

  @override
  ConsumerState<_SignIn> createState() => _SignInState();
}

class _SignInState extends ConsumerState<_SignIn> {
  final _code = TextEditingController();
  late var _byCode = !canReturnFromBrowser;
  var _sent = false;
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _open(String clientId) async {
    await ref.read(signInReturnProvider.notifier).expect();
    final opened = await launchUrl(
      widget.tracker.signInUrl(clientId),
      mode: LaunchMode.externalApplication,
    );
    if (!mounted) return;
    setState(() {
      _sent = opened;
      _error = opened ? null : 'No browser could be opened.';
    });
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
    try {
      await ref
          .read(signInProvider(widget.tracker.id).notifier)
          .signIn(_code.text);
      ref.read(progressSyncProvider).send().ignore();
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
    ref.listen(signInProvider(widget.tracker.id), (_, now) {
      if (now.value == null) return;
      HapticFeedback.mediumImpact().ignore();
      Navigator.pop(context);
    });
    final clientId = ref.watch(clientIdProvider);
    if (clientId.isEmpty) return const _ClientIdForm();
    final name = widget.tracker.name;
    final returned = ref.watch(signInReturnProvider);
    final busy = _busy || returned.isLoading;
    final error =
        _error ??
        switch (returned) {
          AsyncError(:final error) => errorMessage(error),
          _ => null,
        };
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, (icon, text)) in const [
            (Icons.collections_bookmark_rounded, 'See your lists on Home'),
            (Icons.done_all_rounded, 'Have episodes and chapters counted'),
            (Icons.lock_rounded, 'Your password stays between you and them'),
          ].indexed)
            Entrance(
              index: index + 3,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  spacing: 14,
                  children: [
                    Icon(icon, color: colors.primary, size: 22),
                    Expanded(child: Text(text)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          FilledButton.icon(
            onPressed: busy ? null : () => _open(clientId),
            icon: busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Icon(Icons.open_in_new_rounded, size: 20),
            label: Text(
              busy
                  ? 'Connecting'
                  : _sent
                  ? 'Open $name again'
                  : 'Continue with $name',
            ),
          ),
          if (_sent && !_byCode && !busy)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                'Say yes in the browser, and it brings you back here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ),
          if (error != null && !_byCode)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                error,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.error),
              ),
            ),
          AnimatedSize(
            duration: Motion.of(context, Motion.standard),
            curve: Motion.settle,
            child: _byCode ? _codeField(name, busy, error) : null,
          ),
          if (!_byCode)
            TextButton(
              onPressed: () => setState(() => _byCode = true),
              child: Text('$name showed me a code'),
            ),
        ],
      ),
    );
  }

  Widget _codeField(String name, bool busy, String? error) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$name shows a code after you say yes. Bring it here.'),
        const SizedBox(height: 12),
        TextField(
          controller: _code,
          enabled: !busy,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (_) => _connect(),
          decoration: InputDecoration(
            hintText: 'Code',
            errorText: error,
            errorMaxLines: 3,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: busy ? null : _paste,
          icon: const Icon(Icons.content_paste_rounded, size: 20),
          label: const Text('Paste and connect'),
        ),
      ],
    ),
  );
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
  /// The second one makes AniList show a code instead of coming back.
  static final _redirect = canReturnFromBrowser
      ? '$signInAddress'
      : 'https://anilist.co/api/v2/oauth/pin';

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
    ref.change(Settings.anilistClientId, id);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Whoever made this copy of Hoshi has not registered it with AniList '
          'yet. You can do that yourself. It is free and needed only once.',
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
            await Clipboard.setData(ClipboardData(text: _redirect));
            if (context.mounted) showMessage(context, 'Copied');
          },
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: Text(_redirect, maxLines: 1, overflow: TextOverflow.ellipsis),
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
