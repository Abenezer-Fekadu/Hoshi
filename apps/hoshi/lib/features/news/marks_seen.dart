import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/releases/releases.dart';
import '../../core/sources/source_providers.dart';

/// Around whatever shows one title: what is new about it is seen once it
/// opens, so the mark on Updates and the notifications of the system let go of it.
class MarksSeen extends ConsumerStatefulWidget {
  const MarksSeen(this.titleKey, {super.key, required this.child});

  final TitleKey titleKey;
  final Widget child;

  @override
  ConsumerState<MarksSeen> createState() => _MarksSeenState();
}

class _MarksSeenState extends ConsumerState<MarksSeen> {
  @override
  void initState() {
    super.initState();
    // Later, because the frame that opens a page has enough to do.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(releasesProvider.notifier)
          .markTitleSeen(widget.titleKey)
          .ignore();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
