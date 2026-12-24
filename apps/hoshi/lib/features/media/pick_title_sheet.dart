import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/remote_image.dart';

typedef TitleOption<T> = ({
  T value,
  String title,
  String note,
  RemoteFile? cover,
});

/// Lets the person search and point out a title. Starts with the results for
/// [query].
Future<T?> pickTitle<T>(
  BuildContext context, {
  required String title,
  required String query,
  required Future<List<TitleOption<T>>> Function(String query) search,
}) => showFloatingSheet<T>(
  context,
  title: title,
  icon: Icons.travel_explore_rounded,
  builder: (_) => _Picker<T>(query, search),
);

class _Picker<T> extends StatefulWidget {
  const _Picker(this.query, this.search);

  final String query;
  final Future<List<TitleOption<T>>> Function(String query) search;

  @override
  State<_Picker<T>> createState() => _PickerState<T>();
}

class _PickerState<T> extends State<_Picker<T>> {
  late final _text = TextEditingController(text: widget.query);
  late var _results = widget.search(widget.query);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _search() {
    final query = _text.text.trim();
    if (query.isEmpty) return;
    setState(() {
      _results = widget.search(query);
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: math.min(520, MediaQuery.sizeOf(context).height * .6),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: TextField(
            controller: _text,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'Search by name',
              suffixIcon: IconButton(
                tooltip: 'Search',
                icon: const Icon(Icons.search_rounded),
                onPressed: _search,
              ),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder(
            future: _results,
            builder: (context, results) {
              if (results.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (results.hasError) {
                return MessageView.error(results.error!, onRetry: _search);
              }
              final options = results.data!;
              if (options.isEmpty) {
                return const MessageView(
                  icon: Icons.search_off_rounded,
                  title: 'Nothing found',
                  message: 'Try fewer words, or the name in another language.',
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 12),
                itemCount: options.length,
                itemBuilder: (context, index) => Entrance(
                  index: index,
                  child: _row(context, options[index]),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );

  Widget _row(BuildContext context, TitleOption<T> option) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
    leading: SizedBox(
      width: 40,
      child: CoverImage(cover: option.cover, title: option.title, radius: 10),
    ),
    title: Text(option.title, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: option.note.isEmpty ? null : Text(option.note),
    onTap: () => Navigator.pop(context, option.value),
  );
}
