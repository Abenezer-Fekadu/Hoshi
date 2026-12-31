import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/preferences/settings.dart';
import '../../core/widgets/remote_image.dart';
import 'cropped_image.dart';
import 'page_colors.dart';
import 'page_loading.dart';

ImageProvider readerImage(
  RemoteFile file, {
  required bool crop,
  SplitWide split = SplitWide.never,
}) {
  final whole = pageImageProvider(file);
  final page = crop ? CroppedImage(whole) : whole;
  return split == SplitWide.never
      ? page
      : SplitImage(page, rightFirst: split == SplitWide.rightFirst);
}

/// One page of a chapter, with progress while loading and a way to retry.
class PageImage extends StatefulWidget {
  const PageImage({
    super.key,
    required this.file,
    this.number,
    this.onSize,
    this.crop = false,
    this.split = SplitWide.never,
    this.inverted = false,
    this.fitWidth = false,
    this.turnWide = false,
    this.alignment = Alignment.center,
  });

  final RemoteFile file;

  /// Which page of the chapter it is, to say so while it loads.
  final int? number;

  /// Leaves out an empty border.
  final bool crop;

  /// Puts the halves of a wide page below each other.
  final SplitWide split;

  /// Light where it is dark.
  final bool inverted;

  /// As wide as there is room, and as high as it then has to be.
  final bool fitWidth;

  /// Turns a wide page on its side when the space for it is upright.
  final bool turnWide;

  /// Where to put a page that is smaller than its space.
  final Alignment alignment;

  /// Reports height divided by width once the image has loaded.
  final ValueChanged<double>? onSize;

  @override
  State<PageImage> createState() => _PageImageState();
}

class _PageImageState extends State<PageImage> {
  late final _provider = readerImage(
    widget.file,
    crop: widget.crop,
    split: widget.split,
  );
  late final _listener = ImageStreamListener(
    (image, _) {
      final ratio = image.image.height / image.image.width;
      widget.onSize?.call(ratio);
      image.dispose();
      final wide = widget.turnWide && ratio < .85;
      if (wide != _wide && mounted) setState(() => _wide = wide);
    },
    onError: (_, _) {}, // Shown by the errorBuilder below.
  );
  ImageStream? _stream;
  var _attempt = 0;
  var _wide = false;

  bool get _needsSize => widget.onSize != null || widget.turnWide;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_needsSize) _listen();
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
    if (_provider case final EditedImage edited) {
      await edited.evictAll();
    } else {
      await _provider.evict();
    }
    if (!mounted) return;
    setState(() => _attempt++);
    if (_needsSize) _listen();
  }

  @override
  Widget build(BuildContext context) => !_wide
      ? _image()
      : LayoutBuilder(
          builder: (_, space) => space.maxHeight <= space.maxWidth
              ? _image()
              : RotatedBox(quarterTurns: 1, child: _image()),
        );

  Widget _image() => Image(
    key: ValueKey(_attempt),
    image: _provider,
    alignment: widget.alignment,
    fit: widget.fitWidth ? BoxFit.fitWidth : BoxFit.contain,
    width: double.infinity,
    height: widget.fitWidth ? null : double.infinity,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
    frameBuilder: (_, child, frame, synchronous) => frame != null || synchronous
        ? widget.inverted
              ? ColorFiltered(colorFilter: invertedColors, child: child)
              : child
        : PageLoading(widget.file.url, number: widget.number),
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
