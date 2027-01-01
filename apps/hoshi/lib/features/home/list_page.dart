import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../core/home_sections.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/title_tile.dart';
import '../lists/section_tabs.dart';
import '../lists/section_titles.dart';
import 'arrange_sheet.dart';

/// Every list in full, one at a time.
class ListPage extends ConsumerStatefulWidget {
  const ListPage({super.key, required this.type, required this.section});

  final MediaType type;

  /// The id of the section to begin with.
  final String section;

  @override
  ConsumerState<ListPage> createState() => _ListPageState();
}

class _ListPageState extends ConsumerState<ListPage> {
  late var _open = widget.section;

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final signedIn = ref.watch(myListProvider(type)).value != null;
    final sections = [
      for (final (:section, shown: _) in ref.watch(homePartsProvider))
        if (section != HomeSection.unfinished &&
            section != HomeSection.explore &&
            (signedIn || section.status == null))
          (section, titlesOf(ref, section, type, from: 'list')),
    ];
    final open = sections.where((s) => s.$1.id == _open).firstOrNull;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: 'My ${type.name}',
              back: true,
              trailing: FloatingIconButton(
                icon: Icons.dashboard_customize_rounded,
                label: 'Arrange lists',
                onTap: () => showArrangeHome(context),
              ),
            ),
            if (open != null)
              SectionTabs(
                [
                  for (final (section, titles) in sections)
                    (section: section, count: titles.count),
                ],
                type: type,
                open: open.$1,
                onChanged: (section) => setState(() => _open = section.id),
              ),
            Expanded(
              child: FadeSwitcher(
                child: open == null || open.$2.count == 0
                    ? const MessageView(
                        icon: Icons.inbox_rounded,
                        title: 'Nothing here',
                      )
                    : CustomScrollView(
                        key: ValueKey(_open),
                        slivers: [
                          TitleGrid(
                            count: open.$2.count,
                            itemBuilder: open.$2.tile,
                          ),
                          const SliverToBoxAdapter(child: BottomClearance()),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
