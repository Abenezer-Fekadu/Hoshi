import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show RemoteFile;

import '../../core/haptics.dart';
import '../../core/tracking/favourites.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';

/// Makes something a favourite, or no longer one, and says where that counts.
Future<void> toggleFavourite(
  BuildContext context,
  WidgetRef ref,
  FavouriteKey key, {
  required String name,
  RemoteFile? cover,
}) async {
  final on = !ref.read(isFavouriteProvider(key));
  final messenger = ScaffoldMessenger.of(context);
  Haptics.done();
  final sync = ref.read(favouriteSyncProvider);
  final at = sync.sharedWith;
  try {
    await sync.set(key, isFavourite: on, name: name, cover: cover);
    if (!messenger.mounted) return;
    showMessageOn(messenger, switch ((on, at)) {
      (true, null) => 'A favourite, on this device',
      (true, final name?) => 'A favourite, also at $name',
      (false, _) => 'No longer a favourite',
    });
  } on Object catch (error) {
    if (messenger.mounted) showMessageOn(messenger, errorMessage(error));
  }
}

/// The heart in the corner of a page. Beats once when it fills.
class FavouriteButton extends ConsumerWidget {
  const FavouriteButton(
    this.favouriteKey, {
    super.key,
    required this.name,
    this.cover,
  });

  final FavouriteKey favouriteKey;
  final String name;
  final RemoteFile? cover;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(isFavouriteProvider(favouriteKey));
    final label = on ? 'Remove from favourites' : 'Add to favourites';
    return Tooltip(
      message: label,
      child: Pressable(
        label: label,
        selected: on,
        onTap: () => toggleFavourite(
          context,
          ref,
          favouriteKey,
          name: name,
          cover: cover,
        ),
        child: FloatingPanel(
          radius: 24,
          child: SizedBox.square(dimension: 46, child: _Heart(on)),
        ),
      ),
    );
  }
}

/// The same as a row, for sheets.
class FavouriteRow extends ConsumerWidget {
  const FavouriteRow(
    this.favouriteKey, {
    super.key,
    required this.name,
    this.cover,
    this.padding = EdgeInsets.zero,
  });

  final FavouriteKey favouriteKey;
  final String name;
  final RemoteFile? cover;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(isFavouriteProvider(favouriteKey));
    final at = ref.watch(sharedWithProvider);
    return SwitchListTile(
      contentPadding: padding,
      secondary: _Heart(on),
      title: const Text('Favourite'),
      subtitle: Text(
        at == null ? 'Kept on this device' : 'Shown on your profile at $at',
      ),
      value: on,
      onChanged: (_) =>
          toggleFavourite(context, ref, favouriteKey, name: name, cover: cover),
    );
  }
}

class _Heart extends StatelessWidget {
  const _Heart(this.on);

  final bool on;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.of(context, const Duration(milliseconds: 420)),
    reverseDuration: Motion.of(context, Motion.quick),
    switchInCurve: const Cubic(.2, 1.9, .4, 1),
    transitionBuilder: (child, animation) =>
        ScaleTransition(scale: animation, child: child),
    child: Icon(
      on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      key: ValueKey(on),
      size: 22,
      color: on ? Theme.of(context).colorScheme.primary : null,
    ),
  );
}
