import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/haptics.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/sign_in_return.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';

/// Lets somebody choose where they have an account, and then connects that.
Future<void> showConnect(BuildContext context) async {
  final tracker = await showFloatingSheet<Tracker>(
    context,
    title: 'Connect an account',
    subtitle: 'Your list there stays up to date. You can connect both',
    icon: Icons.person_add_rounded,
    builder: (_) => const _Choice(),
  );
  if (tracker != null && context.mounted) await showSignIn(context, tracker);
}

class _Choice extends ConsumerWidget {
  const _Choice();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
    children: [
      for (final tracker in ref.watch(trackersProvider))
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 6,
          ),
          leading: const Icon(Icons.stars_rounded),
          title: Text(tracker.name),
          subtitle: Text(
            tracker is FavouriteKeeper
                ? 'Lists, favourites, profile and stories'
                : 'Your anime and manga lists',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.pop(context, tracker),
        ),
    ],
  );
}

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

  Future<void> _open() async {
    final Uri page;
    try {
      page = await ref
          .read(signInReturnProvider.notifier)
          .begin(widget.tracker);
    } on TrackerException catch (error) {
      if (mounted) setState(() => _error = error.message);
      return;
    }
    final opened = await launchUrl(page, mode: LaunchMode.externalApplication);
    if (!mounted) return;
    setState(() {
      _sent = opened;
      _error = opened ? null : 'No browser could be opened.';
    });
  }

  void _switchTo(Tracker other) {
    final navigator = Navigator.of(context)..pop();
    showSignIn(navigator.context, other).ignore();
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
          .read(signInReturnProvider.notifier)
          .bring(widget.tracker, _code.text);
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
      Haptics.hold();
      Navigator.pop(context);
    });
    final clientId = ref.watch(clientIdProvider(widget.tracker.id));
    if (clientId.isEmpty) return _ClientIdForm(widget.tracker);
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
            onPressed: busy ? null : _open,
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
          Resizing(child: _byCode ? _codeField(name, busy, error) : null),
          // MyAnimeList never shows a code where the browser can come back.
          if (!_byCode && widget.tracker.id == 'anilist')
            TextButton(
              onPressed: () => setState(() => _byCode = true),
              child: Text('$name showed me a code'),
            ),
          if (ref.watch(connectedTrackersProvider).isEmpty)
            for (final other in ref.watch(trackersProvider))
              if (other.id != widget.tracker.id)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextButton(
                    onPressed: busy ? null : () => _switchTo(other),
                    child: Text('Use ${other.name} instead'),
                  ),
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
        Text(
          widget.tracker.id == 'anilist'
              ? '$name shows a code after you say yes. Bring it here.'
              : 'After you say yes, the browser ends on a page that does not '
                    'open. Copy its whole address and bring it here.',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _code,
          enabled: !busy,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (_) => _connect(),
          decoration: InputDecoration(
            hintText: widget.tracker.id == 'anilist' ? 'Code' : 'Address',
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
  const _ClientIdForm(this.tracker);

  final Tracker tracker;

  @override
  ConsumerState<_ClientIdForm> createState() => _ClientIdFormState();
}

class _ClientIdFormState extends ConsumerState<_ClientIdForm> {
  /// How to register an app there, and where that leads without a way back
  /// into the app: AniList shows a code, and at MyAnimeList the code is in the
  /// address of a page that does not exist.
  late final _steps = widget.tracker.id == 'anilist'
      ? (
          page: 'https://anilist.co/settings/developer',
          create: 'Choose “Create New Client” at AniList and name it Hoshi.',
          redirect: 'https://anilist.co/api/v2/oauth/pin',
        )
      : (
          page: 'https://myanimelist.net/apiconfig',
          create:
              'Choose “Create ID” at MyAnimeList and name it Hoshi. As App '
              'Type choose “other”: “web” does not work here.',
          redirect: 'http://localhost/hoshi',
        );

  late final _redirect = canReturnFromBrowser
      ? '${signInAddress(widget.tracker)}'
      : _steps.redirect;

  final _id = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  void _save() {
    final id = _id.text.trim();
    if (!widget.tracker.isClientId(id)) {
      setState(
        () => _error = widget.tracker.id == 'anilist'
            ? 'The client ID is a number.'
            : 'The client ID has 32 letters and digits.',
      );
      return;
    }
    ref.change(Settings.clientId(widget.tracker.id), id);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Whoever made this copy of Hoshi has not registered it with '
          '${widget.tracker.name} yet. You can do that yourself. It is free and needed only once.',
        ),
        const SizedBox(height: 18),
        _Step(1, _steps.create),
        FilledButton.icon(
          onPressed: () => launchUrl(
            Uri.parse(_steps.page),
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
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(hintText: 'Client ID', errorText: _error),
        ),
        const SizedBox(height: 12),
        FilledButton.tonal(onPressed: _save, child: const Text('Continue')),
      ],
    ),
  );
}
