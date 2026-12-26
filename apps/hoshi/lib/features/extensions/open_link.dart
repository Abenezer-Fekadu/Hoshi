import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/links.dart';
import '../../app/router.dart';
import '../../core/sources/link_finder.dart';
import '../../core/widgets/message_view.dart';

/// Opens the title that somebody pasted a link to, or says that nothing here
/// knows the site.
Future<void> openPastedLink(
  BuildContext context,
  WidgetRef ref,
  Uri link,
) async {
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final known = siteLink(link);
  if (known != null) {
    await router.push(known);
    return;
  }
  final title = await ref.read(linkFinderProvider).find(link);
  if (title != null) {
    await router.push(Routes.title(title));
  } else if (messenger.mounted) {
    showMessageOn(
      messenger,
      'None of your extensions can open links to ${link.host}',
    );
  }
}
