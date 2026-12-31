import 'package:material_ui/material_ui.dart';

import '../../core/widgets/floating.dart';
import '../web/web_page.dart';
import 'words.dart';

/// Where the guide is. Everything that explains more than fits into the app
/// leads there, so this is the only line to change when it moves. It is written
/// in the repository `lumen-hoshi-web`.
/// It is written in the repository lumen-hoshi-web.
const guide = '$website/guide/';

/// The parts of the guide. The website has a test that each is
/// there, and `docs/guide.md` leads on from the links of older versions.
enum HelpTopic {
  home('home'),
  extensions('extensions'),
  localSources('local-sources'),
  servers('servers'),
  tracking('tracking'),
  downloads('downloads'),
  incognito('incognito-and-privacy'),
  backups('backups-and-storage');

  const HelpTopic(this.anchor);

  final String anchor;

  Uri get address => Uri.parse('$guide#$anchor');
}

/// Leads from a page to what the guide says about it.
class HelpButton extends StatelessWidget {
  const HelpButton(this.topic, {super.key});

  final HelpTopic topic;

  @override
  Widget build(BuildContext context) => FloatingIconButton(
    icon: Icons.info_outline_rounded,
    label: 'How this works',
    onTap: () => openWebPage(context, topic.address),
  );
}
