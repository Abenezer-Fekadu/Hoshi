import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/widgets/remote_image.dart';

/// One page of a chapter, with progress while loading and a way to retry.
class PageImage extends StatefulWidget {
  const PageImage({super.key, required this.file, this.onSize});

  final RemoteFile file;

  /// Reports height divided by width once the image has loaded.
  final ValueChanged<double>? onSize;

  @override
  State<PageImage> createState() => _PageImageState();
}

class _PageImageState extends State<PageImage> {
  late final _provider = remoteImageProvider(widget.file);
  late final _listener = ImageStreamListener(
    (image, _) {
      widget.onSize?.call(image.image.height / image.image.width);
      image.dispose();
    },
    onError: (_, _) {}, // Shown by the errorBuilder below.
  );
  ImageStream? _stream;
  var _attempt = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.onSize != null) _listen();
  }

  void _listen() {
    _stream?.removeListener(_listener);
    _stream = _provider.resolve(createLocalImageConfiguration(context))
      ..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  Future<void> _retry() async {
    await _provider.evict();
    if (!mounted) return;
    setState(() => _attempt++);
    if (widget.onSize != null) _listen();
  }

  @override
  Widget build(BuildContext context) => Image(
    key: ValueKey(_attempt),
    image: _provider,
    fit: BoxFit.contain,
    width: double.infinity,
    height: double.infinity,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
    frameBuilder: (_, child, frame, synchronous) => frame != null || synchronous
        ? child
        : const Center(child: CircularProgressIndicator()),
    errorBuilder: (_, _, _) => Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('This page did not load.'),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _retry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}
