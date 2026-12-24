import 'package:material_ui/material_ui.dart';

import 'message_view.dart';

/// Sits at the end of a grid. Being built means it is about to be seen, and
/// that is when the next page is requested.
class LoadMore extends StatefulWidget {
  const LoadMore({super.key, required this.error, required this.onLoad});

  final Object? error;
  final VoidCallback onLoad;

  @override
  State<LoadMore> createState() => _LoadMoreState();
}

class _LoadMoreState extends State<LoadMore> {
  @override
  void initState() {
    super.initState();
    if (widget.error == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onLoad();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(
      child: widget.error == null
          ? const CircularProgressIndicator()
          : Column(
              children: [
                Text(errorMessage(widget.error!), textAlign: TextAlign.center),
                TextButton(
                  onPressed: widget.onLoad,
                  child: const Text('Try again'),
                ),
              ],
            ),
    ),
  );
}
