import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show RemoteFile;

import '../../core/widgets/floating.dart';
import 'page_image.dart';

/// Opens one page over the reader, to look at it closely.
Future<void> showFullPage(
  BuildContext context,
  RemoteFile page, {
  required String title,
  required VoidCallback onSave,
}) => Navigator.of(context, rootNavigator: true).push(
  PageRouteBuilder(
    opaque: false,
    barrierColor: const Color(0xF20B0D12),
    transitionsBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) => Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: InteractiveViewer(maxScale: 8, child: PageImage(file: page)),
          ),
          SafeArea(
            minimum: const EdgeInsets.all(12),
            child: Align(
              alignment: Alignment.topCenter,
              child: Row(
                children: [
                  FloatingIconButton(
                    icon: Icons.close_rounded,
                    label: 'Close',
                    onTap: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(color: Colors.white),
                    ),
                  ),
                  FloatingIconButton(
                    icon: Icons.save_alt_rounded,
                    label: 'Save as a picture',
                    onTap: onSave,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);
