import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../core/haptics.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/stories.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/remote_image.dart';
import '../accounts/account_avatar.dart';

/// Opens the stories of the person at [index], and those of the others after.
void showStories(BuildContext context, List<Reel> reels, int index) =>
    Navigator.of(context, rootNavigator: true)
        .push(
          PageRouteBuilder<void>(
            opaque: false,
            transitionDuration: Motion.glide,
            reverseTransitionDuration: Motion.standard,
            pageBuilder: (_, _, _) => StoryViewer(reels, start: index),
            transitionsBuilder: (context, animation, _, child) {
              if (MediaQuery.disableAnimationsOf(context)) return child;
              final settle = CurvedAnimation(
                parent: animation,
                curve: Motion.settle,
              );
              return FadeTransition(
                opacity: settle,
                child: ScaleTransition(
                  scale: Tween(begin: .92, end: 1.0).animate(settle),
                  child: child,
                ),
              );
            },
          ),
        )
        .ignore();

/// One story after the other. A tap goes on or back, holding pauses, and
/// pulling down closes.
class StoryViewer extends ConsumerStatefulWidget {
  const StoryViewer(this.reels, {super.key, required this.start});

  final List<Reel> reels;
  final int start;

  @override
  ConsumerState<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends ConsumerState<StoryViewer>
    with SingleTickerProviderStateMixin {
  static const _width = 520.0;

  late final _pages = PageController(initialPage: widget.start);
  late final _time =
      AnimationController(vsync: this, duration: const Duration(seconds: 6))
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _step(1);
        });
  late var _person = widget.start;
  late final _at = {widget.start: _startOf(widget.start)};
  final _focus = FocusNode();

  /// What was liked here, by the id of the story.
  final _likes = <int, ({bool isLiked, int likes})>{};
  var _pulled = 0.0;

  Reel get _reel => widget.reels[_person];
  Story get _story => _reel.stories[_at[_person]!];

  int _startOf(int person) {
    final reel = widget.reels[person];
    final seen = readSeen(
      ref.read(preferencesProvider).get(Settings.seenStories),
    );
    return reel.startAfter(seen[reel.by.id] ?? 0);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  @override
  void dispose() {
    _time.dispose();
    _pages.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _show() {
    if (!mounted) return;
    markSeen(ref, _story).ignore();
    _time.value = 0;
    _go();
  }

  /// Nothing moves on by itself for somebody who has it read aloud.
  void _go() {
    if (mounted && !MediaQuery.accessibleNavigationOf(context)) {
      _time.forward().ignore();
    }
  }

  void _step(int by) {
    final next = _at[_person]! + by;
    if (next >= 0 && next < _reel.stories.length) {
      setState(() => _at[_person] = next);
      _show();
      return;
    }
    final person = _person + by;
    if (person >= widget.reels.length) {
      Navigator.pop(context);
    } else if (person < 0) {
      _show();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(person);
    } else {
      _pages
          .animateToPage(
            person,
            duration: Motion.standard,
            curve: Motion.settle,
          )
          .ignore();
    }
  }

  Future<void> _like() async {
    final found = ref.read(communityProvider);
    final story = _story;
    if (found == null) return;
    Haptics.done();
    final before =
        _likes[story.id] ?? (isLiked: story.isLiked, likes: story.likes);
    // At once, and as the service has it afterwards.
    setState(
      () => _likes[story.id] = (
        isLiked: !before.isLiked,
        likes: before.likes + (before.isLiked ? -1 : 1),
      ),
    );
    try {
      final after = await ref
          .read(signInProvider(found.tracker.id).notifier)
          .withToken((s) => found.community.like(s.token, story.id));
      if (mounted) setState(() => _likes[story.id] = after);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _likes[story.id] = before);
      showMessage(context, errorMessage(error));
    }
  }

  void _open(String route) {
    final router = GoRouter.of(context);
    Navigator.pop(context);
    router.push(route).ignore();
  }

  KeyEventResult _key(KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.space:
        _step(1);
      case LogicalKeyboardKey.arrowLeft:
        _step(-1);
      case LogicalKeyboardKey.escape:
        Navigator.pop(context);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData.dark().copyWith(
      colorScheme: Theme.of(context).colorScheme.brightness == Brightness.dark
          ? Theme.of(context).colorScheme
          : null,
      textTheme: Theme.of(context).textTheme
          .apply(bodyColor: Colors.white, displayColor: Colors.white),
    ),
    child: Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: (_, event) => _key(event),
      child: GestureDetector(
        onVerticalDragStart: (_) => _time.stop(),
        onVerticalDragUpdate: (drag) => setState(
          () => _pulled = (_pulled + drag.delta.dy).clamp(0, 400).toDouble(),
        ),
        onVerticalDragEnd: (drag) {
          if (_pulled > 110 || (drag.primaryVelocity ?? 0) > 700) {
            Navigator.pop(context);
          } else {
            setState(() => _pulled = 0);
            _go();
          }
        },
        child: Opacity(
          opacity: 1 - _pulled / 700,
          child: Transform.translate(
            offset: Offset(0, _pulled),
            child: Material(
              color: const Color(0xFF0B0D12),
              child: PageView.builder(
                controller: _pages,
                itemCount: widget.reels.length,
                onPageChanged: (person) {
                  setState(() {
                    _person = person;
                    _at[person] ??= _startOf(person);
                  });
                  _show();
                },
                itemBuilder: (context, person) => _page(context, person),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _page(BuildContext context, int person) {
    final reel = widget.reels[person];
    final at = _at[person] ?? _startOf(person);
    final story = reel.stories[at];
    final media = story.media;
    final theme = Theme.of(context);
    final (:isLiked, :likes) =
        _likes[story.id] ?? (isLiked: story.isLiked, likes: story.likes);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (media?.cover case final cover?)
          Opacity(
            opacity: .35,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: Image(
                image: remoteImageProvider(cover),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox(),
              ),
            ),
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xCC0B0D12), Color(0x660B0D12), Color(0xF20B0D12)],
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _width),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Row(
                      spacing: 4,
                      children: [
                        for (var i = 0; i < reel.stories.length; i++)
                          Expanded(
                            child: _Segment(
                              i < at
                                  ? kAlwaysCompleteAnimation
                                  : i > at || person != _person
                                  ? kAlwaysDismissedAnimation
                                  : _time,
                            ),
                          ),
                      ],
                    ),
                  ),
                  ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                    leading: AccountAvatar(reel.by, size: 40),
                    title: Text(reel.by.name),
                    titleTextStyle: theme.textTheme.titleMedium,
                    subtitle: Text(
                      timeAgo(story.at),
                      style: const TextStyle(color: Colors.white70),
                    ),
                    trailing: IconButton(
                      tooltip: 'Close',
                      color: Colors.white,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                    onTap: () => _open(Routes.profileOf(reel.by.id)),
                  ),
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: 'Next',
                      onTap: () => _step(1),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (_) => _time.stop(),
                        onTapUp: (tap) => _step(
                          tap.localPosition.dx <
                                  math.min(
                                        MediaQuery.sizeOf(context).width,
                                        _width,
                                      ) /
                                      3
                              ? -1
                              : 1,
                        ),
                        onTapCancel: _go,
                        onLongPressStart: (_) => _time.stop(),
                        onLongPressEnd: (_) => _go(),
                        child: FadeSwitcher(
                          child: _Body(story, key: ValueKey(story.id)),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Row(
                      spacing: 10,
                      children: [
                        if (media != null)
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _open(
                                Routes.media(media.type, media.ids.anilist),
                              ),
                              icon: const Icon(Icons.arrow_outward_rounded),
                              label: const Text('Open title'),
                            ),
                          )
                        else
                          const Spacer(),
                        TextButton.icon(
                          onPressed: _like,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.white12,
                            minimumSize: const Size(64, 48),
                          ),
                          icon: Icon(
                            isLiked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: isLiked ? const Color(0xFFFF6B81) : null,
                            semanticLabel: isLiked ? 'Liked' : 'Like',
                          ),
                          label: Text('$likes'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment(this.time);

  final Animation<double> time;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(2),
    child: AnimatedBuilder(
      animation: time,
      builder: (_, _) => LinearProgressIndicator(
        value: time.value,
        minHeight: 3,
        color: Colors.white,
        backgroundColor: Colors.white30,
      ),
    ),
  );
}

class _Body extends ConsumerWidget {
  const _Body(this.story, {super.key});

  final Story story;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final media = story.media;
    final title = media == null ? null : ref.watch(titleOfProvider)(media);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          spacing: 20,
          children: [
            if (media != null)
              SizedBox(
                width: 210,
                child: CoverImage(
                  cover: media.cover,
                  title: title!,
                  radius: 24,
                ),
              ),
            if (story.picture case final picture?)
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: Image(
                    image: remoteImageProvider(picture),
                    errorBuilder: (_, _, _) => const SizedBox(),
                  ),
                ),
              ),
            if (story.text.isNotEmpty)
              Text(
                story.text,
                textAlign: TextAlign.center,
                maxLines: 14,
                overflow: TextOverflow.ellipsis,
                style: media == null
                    ? theme.textTheme.titleLarge
                    : theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white70,
                      ),
              ),
            if (title != null)
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
          ],
        ),
      ),
    );
  }
}

/// "5 minutes ago".
String timeAgo(DateTime at, {DateTime? now}) {
  final passed = (now ?? DateTime.now()).difference(at);
  String count(int n, String unit) => '$n $unit${n == 1 ? '' : 's'} ago';
  if (passed.inDays > 0) return count(passed.inDays, 'day');
  if (passed.inHours > 0) return count(passed.inHours, 'hour');
  if (passed.inMinutes > 0) return count(passed.inMinutes, 'minute');
  return 'just now';
}
