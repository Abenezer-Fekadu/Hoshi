import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../core/widgets/remote_image.dart';

class AccountAvatar extends StatelessWidget {
  const AccountAvatar(this.account, {super.key, this.size = 44});

  final Account account;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final avatar = account.avatar;
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: colors.secondaryContainer,
      foregroundImage: avatar == null ? null : remoteImageProvider(avatar),
      // The letter below stays when the picture does not load.
      onForegroundImageError: avatar == null ? null : (_, _) {},
      child: Text(
        account.name.characters.first.toUpperCase(),
        style: TextStyle(color: colors.primary, fontWeight: FontWeight.w800),
      ),
    );
  }
}
