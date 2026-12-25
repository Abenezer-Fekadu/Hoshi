import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../app/router.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';

/// Finds the title that a link to MyAnimeList is about, and opens it.
class MalLinkPage extends ConsumerStatefulWidget {
  const MalLinkPage({super.key, required this.type, required this.id});

  final MediaType type;
  final int id;

  @override
  ConsumerState<MalLinkPage> createState() => _MalLinkPageState();
}

class _MalLinkPageState extends ConsumerState<MalLinkPage> {
  Object? _error;
  var _missing = false;

  @override
  void initState() {
    super.initState();
    _find().ignore();
  }

  Future<void> _find() async {
    try {
      final found = await ref.read(catalogueProvider).byMalIds(widget.type, [
        widget.id,
      ]);
      if (!mounted) return;
      if (found.firstOrNull case final media?) {
        context.replace(Routes.media(widget.type, media.ids.anilist));
      } else {
        setState(() => _missing = true);
      }
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  void _retry() {
    setState(() => _error = null);
    _find().ignore();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PageColumn(
      child: Column(
        children: [
          const PageHeader(title: 'From MyAnimeList', back: true),
          Expanded(
            child: Center(
              child: _missing
                  ? const MessageView(
                      icon: Icons.link_off_rounded,
                      title: 'Not on AniList',
                      message:
                          'Hoshi knows titles from AniList, and it does not '
                          'have this one.',
                    )
                  : _error != null
                  ? MessageView.error(_error!, onRetry: _retry)
                  : const CircularProgressIndicator(),
            ),
          ),
        ],
      ),
    ),
  );
}
