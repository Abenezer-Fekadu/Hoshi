import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, ScrollDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/card_style.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../preferences/preferences.dart';
import 'back_to_top.dart';
import 'cover_flight.dart';
import 'floating.dart';
import 'motion.dart';
import 'remote_image.dart';

/// The layout of a title's own page: the cover above or beside everything
/// else, buttons floating in the corners and a bar floating below. The bar makes
/// room while the person scrolls down.
class TitleScaffold extends ConsumerStatefulWidget {
  const TitleScaffold({
    super.key,
    required this.title,
    required this.cover,
    required this.slivers,
    this.banner,
    this.flight,
    this.actions = const [],
    this.bar,
    this.replacement,
  });

  static const double _maxWidth = 1120;

  final String title;
  final RemoteFile? cover;

  /// A wide picture for the top of the page.
  final RemoteFile? banner;

  /// Present when the page was opened from a cover.
  final CoverFlight? flight;
  final List<Widget> slivers;

  /// In the corner, across from the back button.
  final List<Widget> actions;
  final Widget? bar;

  /// Shown instead of everything but the buttons, when there is an error.
  final Widget? replacement;

  @override
  ConsumerState<TitleScaffold> createState() => _TitleScaffoldState();
}

class _TitleScaffoldState extends ConsumerState<TitleScaffold> {
  final _scroll = ScrollController();
  var _isMoving = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// As with the dock, and with the same setting.
  bool _onScroll(UserScrollNotification scroll) {
    if (scroll.depth != 0) return false;
    final isMoving = switch (scroll.direction) {
      ScrollDirection.reverse =>
        ref.read(preferencesProvider).get(Settings.dockHides),
      ScrollDirection.forward => false,
      ScrollDirection.idle => _isMoving,
    };
    if (isMoving != _isMoving) setState(() => _isMoving = isMoving);
    return false;
  }

  /// Goes to where the page says what the title is about: to [place], or to
  /// the top.
  void _showInfo(GlobalKey? place) {
    setState(() => _isMoving = false);
    // What the bar asked for may only appear in the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final box = place?.currentContext?.findRenderObject();
      goToTop(
        context,
        _scroll.position,
        offset: box == null
            ? 0
            : RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset -
                  MediaQuery.paddingOf(context).top -
                  84,
      );
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        PageWash(cover: widget.cover, height: 560),
        if (wideFile(widget.banner) case final banner?) _Banner(banner),
        widget.replacement ??
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: TitleScaffold._maxWidth,
                ),
                child: _body(context),
              ),
            ),
        SafeArea(
          minimum: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              FloatingIconButton(
                icon: Icons.arrow_back_rounded,
                label: 'Back',
                onTap: () =>
                    context.canPop() ? context.pop() : context.go(Routes.home),
              ),
              const Spacer(),
              ...widget.actions,
            ],
          ),
        ),
        if (widget.bar != null && widget.replacement == null)
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(gutter, 0, gutter, 14),
              child: Entrance(
                index: 4,
                child: _BarState(
                  isMoving: _isMoving,
                  title: widget.title,
                  cover: widget.cover,
                  onInfo: _showInfo,
                  child: widget.bar!,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _body(BuildContext context) {
    final wide = isWide(context);
    final top = MediaQuery.paddingOf(context).top + 84;
    final image = CoverImage(
      cover: widget.cover,
      title: widget.title,
      radius: 28,
      heroTag: widget.flight?.tag,
    );
    final scroll = NotificationListener<UserScrollNotification>(
      onNotification: _onScroll,
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          if (wide)
            SliverToBoxAdapter(child: SizedBox(height: top))
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: top - 20, bottom: 22),
                child: Center(child: SizedBox(width: 196, child: image)),
              ),
            ),
          ...widget.slivers,
          // Room for the floating bar.
          SliverToBoxAdapter(
            child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 112),
          ),
        ],
      ),
    );
    if (!wide) return scroll;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, top, 24, 0),
          child: SizedBox(width: 272, child: image),
        ),
        Expanded(child: scroll),
      ],
    );
  }
}

/// What the bar of a title has to know about its page.
class _BarState extends InheritedWidget {
  const _BarState({
    required this.isMoving,
    required this.title,
    required this.cover,
    required this.onInfo,
    required super.child,
  });

  /// Whether the person is on their way down the page.
  final bool isMoving;
  final String title;
  final RemoteFile? cover;
  final ValueChanged<GlobalKey?> onInfo;

  @override
  bool updateShouldNotify(_BarState old) =>
      old.isMoving != isMoving || old.title != title || old.cover != cover;
}

class _Banner extends StatelessWidget {
  const _Banner(this.file);

  final RemoteFile file;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Entrance(
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x8CFFFFFF), Colors.transparent],
        ).createShader(bounds),
        child: Image(
          image: remoteImageProvider(file),
          height: 320,
          width: double.infinity,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const SizedBox(),
        ),
      ),
    ),
  );
}

/// The name of a title and the most important facts about it.
class TitleHeader extends StatelessWidget {
  const TitleHeader({
    super.key,
    required this.title,
    required this.facts,
    this.genres = const [],
    this.onGenre,
    this.isLoading = false,
    this.children = const [],
  });

  final String title;

  /// Null and empty ones are left out.
  final List<String?> facts;
  final List<String> genres;

  /// Makes the [genres] something to tap.
  final ValueChanged<String>? onGenre;
  final bool isLoading;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final centered = !isWide(context);
    final theme = Theme.of(context);
    final line = facts.nonNulls.where((fact) => fact.isNotEmpty).join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: Column(
        crossAxisAlignment: centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Text(
            title,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: centered
                ? theme.textTheme.headlineSmall
                : theme.textTheme.headlineMedium?.copyWith(fontSize: 44),
          ),
          const SizedBox(height: 8),
          if (isLoading)
            const Skeleton(width: 180, height: 16, radius: 8)
          else if (line.isNotEmpty)
            Text(
              line,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (genres.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: centered ? WrapAlignment.center : WrapAlignment.start,
              children: [
                for (final genre in genres)
                  _Tag(
                    genre,
                    onTap: onGenre == null ? null : () => onGenre!(genre),
                  ),
              ],
            ),
          ],
          ...children,
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tag = DecoratedBox(
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        color: theme.colorScheme.onSurface.withValues(alpha: .1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Text(text, style: theme.textTheme.bodySmall),
      ),
    );
    return onTap == null
        ? tag
        : Pressable(onTap: onTap!, label: 'Find more: $text', child: tag);
  }
}

/// Floats below a title: one large button and a small one. While the person
/// scrolls down it comes apart into three: what the title is about, a wide one
/// in the middle that says which title this is, and the small one.
class TitleBar extends StatelessWidget {
  const TitleBar({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.secondary,
    this.onInfo,
    this.infoKey,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final TitleBarButton secondary;

  /// Called before the page moves to what the title is about.
  final VoidCallback? onInfo;

  /// Marks where that begins. Without it, the page goes to its top.
  final GlobalKey? infoKey;

  @override
  Widget build(BuildContext context) {
    final state = context.dependOnInheritedWidgetOfExactType<_BarState>();
    return LayoutBuilder(
      builder: (context, constraints) => TweenAnimationBuilder(
        tween: Tween(end: (state?.isMoving ?? false) ? 1.0 : 0.0),
        duration: Motion.of(context, Motion.glide),
        curve: Curves.easeInOutCubic,
        builder: (context, apart, _) =>
            _Shape(this, state, apart, constraints.maxWidth),
      ),
    );
  }
}

/// The small button of a [TitleBar].
class TitleBarButton {
  const TitleBarButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
}

/// The bar somewhere between whole, with [apart] at 0, and three pieces at 1.
class _Shape extends StatelessWidget {
  const _Shape(this.bar, this.state, this.apart, this.room);

  /// The pieces are as high as the buttons that lay on the whole bar.
  static const double _wholeHeight = 66, _pieceHeight = 52;

  final TitleBar bar;
  final _BarState? state;
  final double apart;
  final double room;

  double get _height => _between(_wholeHeight, _pieceHeight);

  double _between(double whole, double pieces) =>
      lerpDouble(whole, pieces, apart)!;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final small = bar.secondary;
    final width = _between(room.clamp(0, 400), room.clamp(0, 560));
    // How far the buttons are from the edges of the bar.
    final inset = _between(8, 0);
    final side = _between(64, _pieceHeight);
    return SizedBox(
      width: width,
      height: _height,
      child: Stack(
        children: [
          if (apart < 1)
            Positioned.fill(
              child: Opacity(
                opacity: 1 - apart,
                child: const FloatingPanel(child: SizedBox.expand()),
              ),
            ),
          if (apart > 0)
            Positioned(
              left: 0,
              top: 0,
              child: Opacity(
                opacity: apart,
                child: Transform.scale(
                  scale: _between(.4, 1),
                  child: _button(
                    context,
                    label: 'About this title',
                    onTap: () {
                      bar.onInfo?.call();
                      state?.onInfo(bar.infoKey);
                    },
                    color: colors.surfaceContainerHigh,
                    width: _pieceHeight,
                    height: _height,
                    child: const Icon(Icons.info_outline_rounded),
                  ),
                ),
              ),
            ),
          Positioned(
            left: _between(8, _pieceHeight + 8),
            right: inset + side + 8,
            top: inset,
            bottom: inset,
            child: _open(context),
          ),
          Positioned(
            right: inset,
            top: inset,
            child: _button(
              context,
              label: small.label,
              onTap: small.onTap,
              color: Color.lerp(
                small.selected
                    ? colors.secondaryContainer
                    : colors.surfaceContainerHighest,
                colors.surfaceContainerHigh,
                apart,
              )!,
              width: side,
              height: _height - 2 * inset,
              child: AnimatedSwitcher(
                duration: Motion.of(context, Motion.glide),
                switchInCurve: Motion.spring,
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: Icon(
                  small.icon,
                  key: ValueKey(small.icon),
                  color: small.selected ? colors.primary : colors.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// A piece has no edge or shadow while it lies on the whole bar.
  BoxDecoration _surface(BuildContext context, Color color) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return BoxDecoration(
      color: color,
      borderRadius: context.corner(_height / 2),
      border: Border.all(color: colors.outlineVariant.withValues(alpha: apart)),
      boxShadow: [
        BoxShadow(
          color: Color.fromRGBO(8, 10, 16, (dark ? .5 : .16) * apart),
          blurRadius: 28,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  Widget _button(
    BuildContext context, {
    required String label,
    required VoidCallback onTap,
    required Color color,
    required double width,
    required double height,
    required Widget child,
  }) => Tooltip(
    message: label,
    child: Pressable(
      onTap: onTap,
      label: label,
      radius: height / 2,
      child: Container(
        width: width,
        height: height,
        decoration: _surface(context, color),
        child: child,
      ),
    ),
  );

  Widget _open(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final open = bar.onPressed;
    final piece = DecoratedBox(
      decoration: _surface(
        context,
        Color.lerp(
          open == null ? colors.surfaceContainerHighest : colors.primary,
          colors.surfaceContainerHigh,
          apart,
        )!,
      ),
      child: ClipRRect(
        borderRadius: context.corner(_height / 2),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // One is gone before the other comes, or they could not be read.
            if (apart < .5)
              Opacity(opacity: 1 - apart * 2, child: _whole(context)),
            if (apart > .5)
              Opacity(opacity: apart * 2 - 1, child: _named(context)),
          ],
        ),
      ),
    );
    final title = state?.title ?? '';
    return open == null
        ? piece
        : Pressable(
            onTap: open,
            label: apart < .5 ? bar.label : '${bar.label}, $title',
            radius: _height / 2,
            child: piece,
          );
  }

  Widget _whole(BuildContext context) {
    final theme = Theme.of(context);
    final color = bar.onPressed == null
        ? theme.colorScheme.onSurfaceVariant
        : theme.colorScheme.onPrimary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          Icon(bar.icon, size: 24, color: color),
          Flexible(
            child: Text(
              bar.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _named(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = state?.title ?? '';
    return Row(
      children: [
        // Fills the end of the piece, which cuts it round.
        ExcludeSemantics(
          child: SizedBox(
            width: 46,
            height: _height,
            child: CoverImage(cover: state?.cover, title: title, radius: 0),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          // Two lines of larger letters would not fit.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  bar.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 38,
          height: 38,
          margin: const EdgeInsets.only(right: 7),
          decoration: BoxDecoration(
            color: bar.onPressed == null
                ? colors.surfaceContainerHighest
                : colors.primary,
            borderRadius: context.corner(19),
          ),
          child: Icon(
            bar.icon,
            size: 20,
            color: bar.onPressed == null
                ? colors.onSurfaceVariant
                : colors.onPrimary,
          ),
        ),
      ],
    );
  }
}
