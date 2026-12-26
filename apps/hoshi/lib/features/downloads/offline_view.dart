import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../app/router.dart';
import '../../core/net/offline.dart';
import '../../core/preferences/preferences.dart';
import '../../core/widgets/message_view.dart';

/// In place of what needs a connection. With [type], where there would be
/// downloads of that kind.
class OfflineView extends ConsumerWidget {
  const OfflineView({super.key, this.type});

  final MediaType? type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(offlineProvider) == Offline.chosen;
    return MessageView(
      icon: Icons.cloud_off_rounded,
      title: type == null
          ? chosen
                ? 'Hoshi is offline'
                : 'There is no connection'
          : 'No ${type!.name} downloaded yet',
      message: type == null
          ? 'What you downloaded is on Home. This page comes back with the '
                'connection.'
          : 'While you have a connection, use the arrow next to '
                '${type == MediaType.anime ? 'an episode' : 'a chapter'}.',
      action: chosen
          ? FilledButton(
              onPressed: () => ref.change(Settings.offline, false),
              child: const Text('Go online'),
            )
          : type == null
          ? FilledButton(
              onPressed: () => context.go(Routes.home),
              child: const Text('To Home'),
            )
          : null,
    );
  }
}
