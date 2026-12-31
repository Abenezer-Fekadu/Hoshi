import 'package:flutter/rendering.dart' show ScrollDirection;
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
  var _isSmall = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// As with the dock, and with the same setting.
  bool _onScroll(UserScrollNotification scroll) {
    if (scroll.depth != 0) return false;
    final isSmall = switch (scroll.direction) {
      ScrollDirection.reverse =>
        ref.read(preferencesProvider).get(Settings.dockHides),
      ScrollDirection.forward => false,
      ScrollDirection.idle => _isSmall,
    };
    if (isSmall != _isSmall) setState(() => _isSmall = isSmall);
    return false;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        PageWash(cover: widget.cover, height: 560),
        if (widget.banner case final banner?) _Banner(banner),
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
                  isSmall: _isSmall,
                  onUp: () {
                    setState(() => _isSmall = false);
                    goToTop(context, _scroll);
                  },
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

/// Tells the bar of a title how much room it may take.
class _BarState extends InheritedWidget {
  const _BarState({
    required this.isSmall,
    required this.onUp,
    required super.child,
  });

  final bool isSmall;
  final VoidCallback onUp;

  @override
  bool updateShouldNotify(_BarState old) => old.isSmall != isSmall;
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
/// scrolls down, only their pictures are left, and one that leads back up.
class TitleBar extends StatelessWidget {
  const TitleBar({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.secondary,
  });

  static const double _button = 64;

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Widget secondary;

  @override
  Widget build(BuildContext context) {
    final state = context.dependOnInheritedWidgetOfExactType<_BarState>();
    final isSmall = state?.isSmall ?? false;
    final duration = Motion.of(context, Motion.glide);
    return LayoutBuilder(
      builder: (context, space) {
        final full = space.maxWidth.clamp(0.0, 400.0);
        return AnimatedContainer(
          duration: duration,
          curve: Motion.settle,
          width: isSmall ? _button * 3 + 8 * 4 + 2 : full,
          child: FloatingPanel(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: Tooltip(
                      message: isSmall ? label : '',
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          minimumSize: const Size(0, 50),
                        ),
                        onPressed: onPressed,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(icon, size: 24),
                            Flexible(
                              child: AnimatedSize(
                                duration: duration,
                                curve: Motion.settle,
                                alignment: Alignment.centerLeft,
                                child: isSmall
                                    ? const SizedBox(height: 24)
                                    : Padding(
                                        padding: const EdgeInsets.only(left: 8),
                                        child: Text(
                                          label,
                                          maxLines: 1,
                                          softWrap: false,
                                          overflow: TextOverflow.fade,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  secondary,
                  // Grows out of the edge.
                  ClipRect(
                    child: AnimatedAlign(
                      duration: duration,
                      curve: Motion.settle,
                      alignment: Alignment.centerRight,
                      widthFactor: isSmall ? 1 : 0,
                      heightFactor: 1,
                      child: ExcludeSemantics(
                        excluding: !isSmall,
                        child: ExcludeFocus(
                          excluding: !isSmall,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: TitleBarButton(
                              icon: Icons.arrow_upward_rounded,
                              label: 'Back to top',
                              selected: false,
                              onTap: () => state?.onUp(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class TitleBarButton extends StatelessWidget {
  const TitleBarButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: Pressable(
        label: label,
        radius: 25,
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.standard),
          width: 64,
          height: 50,
          decoration: BoxDecoration(
            color: selected
                ? colors.secondaryContainer
                : colors.surfaceContainerHighest,
            borderRadius: context.corner(25),
          ),
          child: AnimatedSwitcher(
            duration: Motion.of(context, Motion.glide),
            switchInCurve: Motion.spring,
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: animation, child: child),
            child: Icon(
              icon,
              key: ValueKey(icon),
              color: selected ? colors.primary : colors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
