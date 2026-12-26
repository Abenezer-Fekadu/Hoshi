import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/stories.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/load_more.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../accounts/account_avatar.dart';

/// Who follows somebody, or whom they follow.
class PeoplePage extends ConsumerStatefulWidget {
  const PeoplePage({super.key, required this.id, required this.followers});

  final int id;
  final bool followers;

  @override
  ConsumerState<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends ConsumerState<PeoplePage> {
  final _people = <Account>[];
  var _page = 0;
  var _more = true;
  Object? _error;

  Future<void> _load() async {
    final found = ref.read(communityProvider);
    if (found == null) return setState(() => _more = false);
    setState(() => _error = null);
    try {
      final next = await ref
          .read(signInProvider(found.tracker.id).notifier)
          .withToken(
            (s) => found.community.people(
              s.token,
              widget.id,
              followers: widget.followers,
              page: _page + 1,
            ),
          );
      if (!mounted) return;
      setState(() {
        _page++;
        _people.addAll(next.people);
        _more = next.more;
      });
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PageColumn(
      child: Column(
        children: [
          PageHeader(
            title: widget.followers ? 'Followers' : 'Following',
            back: true,
          ),
          Expanded(
            child: !_more && _people.isEmpty
                ? const MessageView(
                    icon: Icons.group_rounded,
                    title: 'Nobody yet',
                  )
                : ListView.builder(
                    padding: EdgeInsets.only(
                      bottom: BottomClearance.of(context),
                    ),
                    itemCount: _people.length + (_more ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _people.length) {
                        return LoadMore(
                          key: ValueKey((_page, _error)),
                          error: _error,
                          onLoad: _load,
                        );
                      }
                      final person = _people[index];
                      return Entrance(
                        index: index < 10 ? index : 0,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: gutter,
                            vertical: 4,
                          ),
                          leading: AccountAvatar(person),
                          title: Text(person.name),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () =>
                              context.push(Routes.profileOf(person.id)),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );
}
