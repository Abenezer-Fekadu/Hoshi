import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/updates/updates.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import 'notes_view.dart';
import 'update_sheet.dart';

/// What changed in every version, newest first.
class ReleasesPage extends ConsumerStatefulWidget {
  const ReleasesPage({super.key});

  @override
  ConsumerState<ReleasesPage> createState() => _ReleasesPageState();
}

class _ReleasesPageState extends ConsumerState<ReleasesPage> {
  Future<void> _check({bool onlyIfOld = false}) =>
      ref.read(updateCheckProvider.notifier).check(onlyIfOld: onlyIfOld);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _check(onlyIfOld: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (:releases, checking: _, :error) = ref.watch(updateCheckProvider);
    final newest = ref.watch(newReleaseProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: PageColumn(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeader(title: 'Release notes', back: true),
              Expanded(
                child: releases == null
                    ? error == null
                          ? const Center(child: CircularProgressIndicator())
                          : MessageView(
                              icon: Icons.cloud_off_rounded,
                              title: 'This could not be loaded',
                              message: error,
                              action: FilledButton(
                                onPressed: _check,
                                child: const Text('Try again'),
                              ),
                            )
                    : releases.isEmpty
                    ? const MessageView(
                        icon: Icons.new_releases_rounded,
                        title: 'No releases yet',
                        message: 'Notes appear here with the first one.',
                      )
                    : RefreshIndicator(
                        onRefresh: _check,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            for (final (index, release) in releases.indexed)
                              Entrance(
                                index: index,
                                child: Card(
                                  margin: const EdgeInsets.fromLTRB(
                                    gutter,
                                    0,
                                    gutter,
                                    14,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      spacing: 18,
                                      children: [
                                        ReleaseNotes(release),
                                        if (release == newest)
                                          UpdateButton(release),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            const BottomClearance(),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
