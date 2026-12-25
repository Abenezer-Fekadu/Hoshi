import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/widgets/page_header.dart';
import 'catalog_feed.dart';

/// Everything on one shelf.
class ShelfPage extends StatelessWidget {
  const ShelfPage({super.key, required this.type, required this.shelf});

  final MediaType type;
  final Shelf shelf;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          PageHeader(title: shelf.label(type), back: true),
          Expanded(
            child: CatalogFeedView(
              shelfFeedProvider((type: type, shelf: shelf)),
            ),
          ),
        ],
      ),
    ),
  );
}
