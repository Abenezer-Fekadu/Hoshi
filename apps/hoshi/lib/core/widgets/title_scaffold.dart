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
                  isMoving: _isMoving,
                  title: widget.title,
                  cover: widget.cover,
                  onUp: () {
                    setState(() => _isMoving = false);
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

/// What the bar of a title has to know about its page.
class _BarState extends InheritedWidget {
  const _BarState({
    required this.isMoving,
    required this.title,
    required this.cover,
    required this.onUp,
    required super.child,
  });

  /// Whether the person is on their way down the page.
  final bool isMoving;
  final String title;
  final RemoteFile? cover;
  final VoidCallback onUp;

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
/// scrolls down, when the top of the page is out of sight, the large one says
/// which title this is, and stands between the small one and a way back up.
class TitleBar extends StatelessWidget {
  const TitleBar({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.secondary,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final TitleBarButton secondary;

  @override
  Widget build(BuildContext context) {
    final state = context.dependOnInheritedWidgetOfExactType<_BarState>();
    final isMoving = state?.isMoving ?? false;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: isMoving ? 560 : 400),
      child: AnimatedSwitcher(
        duration: Motion.of(context, Motion.standard),
        switchInCurve: Motion.settle,
        switchOutCurve: Motion.settle,
        layoutBuilder: (child, before) => Stack(
          alignment: Alignment.bottomCenter,
          children: [...before, ?child],
        ),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween(begin: .9, end: 1.0).animate(animation),
            child: child,
          ),
        ),
        child: isMoving
            ? _MovingBar(this, state!, key: const ValueKey(true))
            : _bar(),
      ),
    );
  }

  Widget _bar() => FloatingPanel(
    key: const ValueKey(false),
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, size: 24),
              label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
          secondary,
        ],
      ),
    ),
  );
}

class _MovingBar extends StatelessWidget {
  const _MovingBar(this.bar, this.state, {super.key});

  static const double _height = 64;

  final TitleBar bar;
  final _BarState state;

  @override
  Widget build(BuildContext context) {
    final TitleBarButton(:icon, :label, :selected, :onTap) = bar.secondary;
    return Row(
      spacing: 10,
      children: [
        _round(context, icon, label, onTap, selected: selected),
        Expanded(child: _open(context)),
        _round(context, Icons.arrow_upward_rounded, 'Back to top', state.onUp),
      ],
    );
  }

  Widget _round(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool selected = false,
  }) => Tooltip(
    message: label,
    child: Pressable(
      onTap: onTap,
      label: label,
      radius: _height / 2,
      child: FloatingPanel(
        radius: _height / 2,
        child: SizedBox.square(
          dimension: _height,
          child: Icon(
            icon,
            color: selected ? Theme.of(context).colorScheme.primary : null,
          ),
        ),
      ),
    ),
  );

  Widget _open(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final pill = FloatingPanel(
      radius: _height / 2,
      child: SizedBox(
        height: _height,
        child: Row(
          children: [
            // Fills the end of the pill, which cuts it round.
            ExcludeSemantics(
              child: SizedBox(
                width: 58,
                height: _height,
                child: CoverImage(
                  cover: state.cover,
                  title: state.title,
                  radius: 0,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.title,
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
            const SizedBox(width: 8),
            Container(
              width: 44,
              height: 44,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                color: bar.onPressed == null
                    ? colors.surfaceContainerHighest
                    : colors.primary,
                borderRadius: context.corner(22),
              ),
              child: Icon(
                bar.icon,
                size: 22,
                color: bar.onPressed == null
                    ? colors.onSurfaceVariant
                    : colors.onPrimary,
              ),
            ),
          ],
        ),
      ),
    );
    final open = bar.onPressed;
    return open == null
        ? pill
        : Pressable(
            onTap: open,
            label: '${bar.label}, ${state.title}',
            radius: _height / 2,
            child: pill,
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
