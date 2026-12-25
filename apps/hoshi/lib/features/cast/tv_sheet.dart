import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cast/tv.dart';
import '../../core/widgets/floating_sheet.dart';
import '../settings/settings_widgets.dart';
import 'cast_controller.dart';

/// Lets the person pick a television and links it. Null when they did not.
Future<Tv?> showTvSheet(BuildContext context) => showFloatingSheet<Tv>(
  context,
  title: 'Play on a TV',
  subtitle: 'In the same Wi-Fi as this device',
  icon: Icons.cast_rounded,
  builder: (_) => const _Tvs(),
);

class _Tvs extends ConsumerStatefulWidget {
  const _Tvs();

  @override
  ConsumerState<_Tvs> createState() => _TvsState();
}

class _TvsState extends ConsumerState<_Tvs> {
  StreamSubscription<List<Tv>>? _search;
  var _found = const <Tv>[];
  Tv? _connecting;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _look();
  }

  void _look() {
    _search?.cancel().ignore();
    _search = ref
        .read(tvFinderProvider)
        .find()
        .listen(
          (found) => setState(() => _found = found),
          onError: (Object error) => debugPrint('No TVs: $error'),
          onDone: () => setState(() => _search = null),
        );
  }

  @override
  void dispose() {
    _search?.cancel().ignore();
    super.dispose();
  }

  Future<void> _link(Tv tv) async {
    setState(() {
      _connecting = tv;
      _problem = null;
    });
    try {
      await ref.read(castProvider.notifier).link(tv);
      if (mounted) Navigator.pop(context, tv);
    } on Object catch (error) {
      debugPrint('Not connected: $error');
      if (!mounted) return;
      setState(() {
        _connecting = null;
        _problem = '${tv.name} did not answer. Is it switched on?';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final linked = ref.watch(castProvider.select((cast) => cast.tv));
    final colors = Theme.of(context).colorScheme;
    final searching = _search != null;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        if (linked != null)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: Icon(Icons.cast_connected_rounded, color: colors.primary),
            title: Text(linked.name),
            subtitle: const Text('Linked. Episodes you open play there'),
            trailing: TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await ref.read(castProvider.notifier).unlink();
              },
              child: const Text('Disconnect'),
            ),
          ),
        for (final tv in _found)
          if (tv != linked)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: const Icon(Icons.tv_rounded),
              title: Text(tv.name),
              subtitle: Text(tv.kind),
              enabled: _connecting == null,
              trailing: _connecting == tv
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : null,
              onTap: () => _link(tv),
            ),
        if (_problem case final problem?)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
            child: Text(problem, style: TextStyle(color: colors.error)),
          ),
        if (searching)
          const ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 24),
            leading: SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            title: Text('Looking for TVs…'),
          )
        else
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: const Icon(Icons.refresh_rounded),
            title: const Text('Look again'),
            subtitle: _found.isEmpty
                ? const Text(
                    'None found. The TV has to be on, and in the same Wi-Fi. '
                    'A VPN can hide it.',
                  )
                : null,
            onTap: () => setState(_look),
          ),
      ],
    );
  }
}

/// For the settings.
class TvRow extends ConsumerWidget {
  const TvRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tv = ref.watch(castProvider.select((cast) => cast.tv));
    return LinkRow(
      tv == null ? 'Link a TV' : 'Linked to ${tv.name}',
      subtitle: tv == null
          ? 'Or use the button in the player'
          : 'Episodes you open play there',
      icon: tv == null ? Icons.cast_rounded : Icons.cast_connected_rounded,
      onTap: () => showTvSheet(context),
    );
  }
}
