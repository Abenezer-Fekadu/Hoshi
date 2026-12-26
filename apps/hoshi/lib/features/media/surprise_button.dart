import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import 'surprise.dart';

/// For evenings when nothing on the list seems right.
class SurpriseButton extends ConsumerStatefulWidget {
  const SurpriseButton({super.key});

  @override
  ConsumerState<SurpriseButton> createState() => _SurpriseButtonState();
}

class _SurpriseButtonState extends ConsumerState<SurpriseButton> {
  var _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    _busy = true;
    Haptics.done();
    try {
      await ref.read(surpriseProvider).open(GoRouter.of(context));
    } on Object catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => FloatingIconButton(
    icon: Icons.shuffle_rounded,
    label: 'Surprise me',
    onTap: _open,
  );
}
