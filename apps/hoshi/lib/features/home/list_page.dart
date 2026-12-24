import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/theme.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/list_order.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/title_tile.dart';
import '../media/media_tile.dart';

/// The person's whole list, one status at a time.
class ListPage extends ConsumerStatefulWidget {
  const ListPage({super.key, required this.type, required this.status});

  final MediaType type;
  final ListStatus status;

  @override
  ConsumerState<ListPage> createState() => _ListPageState();
}

class _ListPageState extends ConsumerState<ListPage> {
  late var _status = widget.status;

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AsyncView(
          value: ref.watch(myListProvider(type)),
          onRetry: () => ref.invalidate(myListProvider(type)),
          data: (list) {
            final all = list ?? const <ListItem>[];
            final items = inOrder(
              ref.setting(Settings.listOrder),
              all.where((item) => item.entry.status == _status),
              ref.watch(titleOfProvider),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageHeader(title: 'My ${type.name}', back: true),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
                  child: Row(
                    spacing: 8,
                    children: [
                      for (final status in ListStatus.values)
                        ChoiceChip(
                          label: Text(
                            '${status.label(type)} '
                            '${all.where((i) => i.entry.status == status).length}',
                          ),
                          showCheckmark: false,
                          selected: status == _status,
                          onSelected: (_) => setState(() => _status = status),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: FadeSwitcher(
                    child: items.isEmpty
                        ? const MessageView(
                            icon: Icons.inbox_rounded,
                            title: 'Nothing here',
                          )
                        : CustomScrollView(
                            key: ValueKey(_status),
                            slivers: [
                              TitleGrid(
                                count: items.length,
                                itemBuilder: (index) =>
                                    ListItemTile(items[index], from: 'my-list'),
                              ),
                              const SliverToBoxAdapter(
                                child: BottomClearance(),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
