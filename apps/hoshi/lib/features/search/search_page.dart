import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/theme.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/link_finder.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../discover/catalog_feed.dart';
import '../extensions/open_link.dart';
import 'filter_sheet.dart';
import 'filter_words.dart';
import 'search_feed.dart';
import 'search_memory.dart';
import 'search_start.dart';

/// Finds titles in the catalogue by words, filters or both.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, this.genre, this.showFilters = false});

  /// Something to look for right away.
  final String? genre;
  final bool showFilters;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  /// Long enough not to search for half a word. AniList allows few requests.
  static const _pause = Duration(milliseconds: 600);

  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _typing;
  var _words = '';
  late var _filters = SearchFilters(genres: {?widget.genre});

  @override
  void initState() {
    super.initState();
    if (widget.showFilters) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openFilters());
    }
  }

  @override
  void dispose() {
    _typing?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  MediaType get _type => ref.read(preferencesProvider).get(Settings.mediaType);

  void _submit(String text) {
    _typing?.cancel();
    final link = webAddress(text);
    if (link != null) {
      _text.clear();
      openPastedLink(context, ref, link);
    }
    setState(() => _words = link == null ? text.trim() : '');
    if (const {'hoshi', 'ほし', '星'}.contains(_words.toLowerCase())) {
      showMessage(context, 'You found it. ★ Hoshi means star');
    }
  }

  void _change(SearchFilters filters) {
    // Words that are still being typed belong to it as well.
    _submit(_text.text);
    setState(() => _filters = filters);
  }

  void _open(SearchRequest search) {
    _typing?.cancel();
    _focus.unfocus();
    _text.text = search.words;
    if (search.type != _type) {
      ref.change(Settings.mediaType, search.type).ignore();
    }
    setState(() {
      _words = search.words;
      _filters = search.filters;
    });
  }

  Future<void> _openFilters() async {
    if (!mounted) return;
    _focus.unfocus();
    final type = _type;
    final choice = await chooseFilters(context, type, (
      filters: _filters,
      hideMine: ref.read(preferencesProvider).get(Settings.searchHidesMine),
    ));
    if (choice == null || !mounted) return;
    await ref.change(Settings.searchHidesMine, choice.hideMine);
    if (mounted) _change(choice.filters);
  }

  @override
  Widget build(BuildContext context) {
    final type = ref.setting(Settings.mediaType);
    // What does not exist for the other type is not asked for.
    final filters = _filters.copyWith(
      formats: {..._filters.formats.where((format) => format.type == type)},
      origins: type == MediaType.manga ? const {} : null,
      season: type == MediaType.manga ? (null,) : null,
    );
    final search = SearchRequest(type, words: _words, filters: filters);
    final hideMine =
        ref.setting(Settings.searchHidesMine) &&
        ref.watch(myListProvider(type)).value != null;
    final look = ref.setting(Settings.searchLook);
    final key = (search: search, hideMine: hideMine);
    if (!search.isEmpty) {
      // Only what led somewhere is worth remembering.
      ref.listen(searchFeedProvider(key), (_, feed) {
        if (feed.value?.entries.isNotEmpty ?? false) ref.remember(search);
      });
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeader(
              title: 'Search',
              back: true,
              trailing: MediaTypeSwitch(),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: gutter),
              child: _field(type),
            ),
            _tools(search, hideMine: hideMine, look: look),
            Expanded(
              child: FadeSwitcher(
                child: search.isEmpty
                    ? SearchStart(type, key: ValueKey(type), onOpen: _open)
                    : CatalogFeedView(
                        searchFeedProvider(key),
                        key: ValueKey(key),
                        asRows: look == SearchLook.details,
                        nothing: _nothing(search, hideMine: hideMine),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(MediaType type) => ValueListenableBuilder(
    valueListenable: _text,
    builder: (context, value, _) => TextField(
      controller: _text,
      focusNode: _focus,
      autofocus: widget.genre == null && !widget.showFilters,
      textInputAction: TextInputAction.search,
      onSubmitted: _submit,
      onChanged: (text) {
        _typing?.cancel();
        _typing = Timer(_pause, () => _submit(text));
      },
      decoration: InputDecoration(
        hintText: type == MediaType.anime
            ? 'Name or link of an anime'
            : 'Name or link of a manga',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: value.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  _text.clear();
                  _submit('');
                },
              ),
      ),
    ),
  );

  /// One line of what can be changed, and what is asked for so far.
  Widget _tools(
    SearchRequest search, {
    required bool hideMine,
    required SearchLook look,
  }) {
    final colors = Theme.of(context).colorScheme;
    final filters = search.filters;
    final count = filters.count + (hideMine ? 1 : 0);
    final posters = look == SearchLook.posters;
    final kept = ref.searches(Settings.savedSearches).contains(search);
    Widget line(List<Widget> chips) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.only(start: gutter, end: 8),
      child: Row(spacing: 8, children: chips),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: line([
                  ActionChip(
                    avatar: Icon(
                      Icons.tune_rounded,
                      size: 18,
                      color: count > 0 ? colors.onPrimary : colors.onSurface,
                    ),
                    label: Text(count == 0 ? 'Filters' : 'Filters, $count'),
                    labelStyle: count == 0
                        ? null
                        : TextStyle(
                            color: colors.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                    backgroundColor: count > 0 ? colors.primary : null,
                    onPressed: _openFilters,
                  ),
                  _OrderChip(
                    filters.order,
                    hasWords: search.words.isNotEmpty,
                    onChanged: (order) =>
                        _change(_filters.copyWith(order: order)),
                  ),
                ]),
              ),
              if (!search.isEmpty) ...[
                IconButton(
                  tooltip: posters ? 'Show details' : 'Show posters',
                  icon: Icon(
                    posters
                        ? Icons.view_agenda_rounded
                        : Icons.grid_view_rounded,
                    size: 22,
                  ),
                  onPressed: () => ref.change(
                    Settings.searchLook,
                    posters ? SearchLook.details : SearchLook.posters,
                  ),
                ),
                IconButton(
                  tooltip: kept
                      ? 'No longer keep this search'
                      : 'Keep this search',
                  icon: Icon(
                    kept
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    size: 22,
                    color: kept ? colors.primary : null,
                  ),
                  onPressed: () {
                    ref.keep(search, kept: !kept);
                    if (!kept) {
                      showMessage(
                        context,
                        'Kept. It is here whenever the search is empty.',
                      );
                    }
                  },
                ),
              ],
              const SizedBox(width: gutter - 8),
            ],
          ),
          if (count > 0)
            line([
              if (hideMine)
                InputChip(
                  label: const Text('Not on my list'),
                  deleteButtonTooltipMessage: 'Remove filter',
                  onDeleted: () => ref.change(Settings.searchHidesMine, false),
                ),
              for (final (:label, :without) in describe(filters, search.type))
                InputChip(
                  label: Text(label),
                  deleteButtonTooltipMessage: 'Remove filter',
                  onDeleted: () => _change(without),
                ),
            ]),
        ],
      ),
    );
  }

  Widget _nothing(SearchRequest search, {required bool hideMine}) {
    final filtered = search.filters.count > 0 || hideMine;
    return MessageView(
      icon: Icons.search_off_rounded,
      title: 'Nothing found',
      message: filtered
          ? 'Take away a filter or two.'
          : 'Check the spelling or try fewer words.',
      action: !filtered
          ? null
          : FilledButton(
              onPressed: () {
                ref.change(Settings.searchHidesMine, false).ignore();
                _change(SearchFilters(order: _filters.order));
              },
              child: const Text('Remove all filters'),
            ),
    );
  }
}

class _OrderChip extends StatelessWidget {
  const _OrderChip(
    this.order, {
    required this.hasWords,
    required this.onChanged,
  });

  final SearchOrder order;
  final bool hasWords;
  final ValueChanged<SearchOrder> onChanged;

  @override
  Widget build(BuildContext context) {
    // Without words there is nothing to match, so the popular ones come first.
    final now = order == SearchOrder.relevance && !hasWords
        ? SearchOrder.popular
        : order;
    return MenuAnchor(
      menuChildren: [
        for (final option in SearchOrder.values)
          if (hasWords || option != SearchOrder.relevance)
            MenuItemButton(
              leadingIcon: Icon(
                option == now ? Icons.check_rounded : null,
                size: 20,
              ),
              onPressed: () => onChanged(option),
              child: Text(option.label),
            ),
      ],
      builder: (context, menu, _) => ActionChip(
        avatar: Icon(
          Icons.swap_vert_rounded,
          size: 18,
          color: Theme.of(context).colorScheme.onSurface,
        ),
        tooltip: 'Change the order',
        label: Text(now.label),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}
