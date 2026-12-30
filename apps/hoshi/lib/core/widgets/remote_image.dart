import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/card_style.dart';
import '../local/arriving_files.dart';
import 'image_store.dart';
import 'motion.dart';

/// Also takes files on this device, for what was downloaded.
ImageProvider remoteImageProvider(RemoteFile file) => file.url.isScheme('file')
    ? FileImage(File.fromUri(file.url))
    : CachedNetworkImageProvider(
        '${file.url}',
        headers: file.headers,
        cacheManager: coverStore,
      );

/// The same for a page of a chapter.
ImageProvider pageImageProvider(RemoteFile file) => file.url.isScheme('file')
    ? ArrivingImage(file.url.toFilePath())
    : CachedNetworkImageProvider(
        '${file.url}',
        headers: file.headers,
        cacheManager: pageStore,
      );

/// A cover. Shows the title's initial while loading and if loading fails.
class CoverImage extends StatelessWidget {
  const CoverImage({
    super.key,
    required this.cover,
    required this.title,
    this.radius = 20,
    this.heroTag,
    this.shape = 2 / 3,
    this.otherwise,
  });

  /// What to show without a picture, in place of the initial it is given.
  final Widget Function(Widget initial)? otherwise;

  /// How wide it is for its height.
  final double shape;
  final RemoteFile? cover;
  final String title;
  final double radius;

  /// See `CoverFlight`.
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: Text(
          title.characters.firstOrNull?.toUpperCase() ?? '',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: colors.onSurfaceVariant.withValues(alpha: .5)),
        ),
      ),
    );
    final file = cover;
    Widget nothing() => otherwise?.call(placeholder) ?? placeholder;
    final image = ClipRRect(
      borderRadius: context.corner(radius),
      child: file == null
          ? nothing()
          : file.url.isScheme('file')
          ? Image(
              // Pages are much larger than a cover has to be.
              image: ResizeImage(
                FileImage(File.fromUri(file.url)),
                width: 480,
                policy: ResizeImagePolicy.fit,
              ),
              fit: BoxFit.cover,
              frameBuilder: (_, child, frame, _) =>
                  frame == null ? placeholder : child,
              errorBuilder: (_, _, _) => nothing(),
            )
          : CachedNetworkImage(
              imageUrl: '${file.url}',
              cacheManager: coverStore,
              httpHeaders: file.headers,
              fit: BoxFit.cover,
              fadeInDuration: Motion.quick,
              fadeOutDuration: Motion.quick,
              placeholder: (_, _) => placeholder,
              errorWidget: (_, _, _) => nothing(),
            ),
    );
    return AspectRatio(
      aspectRatio: shape,
      child: heroTag == null || !CardStyle.of(context).flights
          ? image
          : Hero(tag: heroTag!, child: image),
    );
  }
}

/// The colours of a cover as a soft wash, for behind other things.
///
/// The picture is decoded a few pixels wide and stretched. That looks blurred
/// and, unlike a real blur, costs nothing while scrolling.
class CoverWash extends StatelessWidget {
  const CoverWash({super.key, required this.cover, this.opacity = 1});

  final RemoteFile? cover;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final file = cover;
    return ExcludeSemantics(
      child: FadeSwitcher(
        child: file == null
            ? const SizedBox.expand()
            : Image(
                key: ValueKey(file.url),
                image: ResizeImage(remoteImageProvider(file), width: 12),
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
                opacity: AlwaysStoppedAnimation(opacity),
                errorBuilder: (_, _, _) => const SizedBox.expand(),
              ),
      ),
    );
  }
}

/// A [CoverWash] at the top of a page that fades into the background.
class PageWash extends StatelessWidget {
  const PageWash({super.key, required this.cover, this.height = 460});

  final RemoteFile? cover;
  final double height;

  @override
  Widget build(BuildContext context) => !CardStyle.of(context).glow
      ? const SizedBox.shrink()
      : IgnorePointer(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Colors.transparent],
            ).createShader(bounds),
            child: SizedBox(
              height: height,
              width: double.infinity,
              // Stretched this far the few pixels would show, so blur them too.
              // The clip keeps the blur from spreading past the mask.
              child: ClipRect(
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(
                    sigmaX: 40,
                    sigmaY: 40,
                    tileMode: TileMode.mirror,
                  ),
                  child: CoverWash(cover: cover, opacity: .42),
                ),
              ),
            ),
          ),
        );
}
