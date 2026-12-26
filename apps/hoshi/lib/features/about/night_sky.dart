import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/floating.dart';

/// For the curious: tap the star on the About page often enough.
class NightSky extends StatefulWidget {
  const NightSky({super.key});

  @override
  State<NightSky> createState() => _NightSkyState();
}

class _NightSkyState extends State<NightSky>
    with SingleTickerProviderStateMixin {
  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(minutes: 10),
  );
  final _random = math.Random();
  late final _stars = [for (var i = 0; i < 140; i++) _star()];

  /// The ones put there by hand.
  final _own = <_Star>[];

  _Star _star([Offset? at]) => (
    at: at ?? Offset(_random.nextDouble(), _random.nextDouble()),
    size: at == null
        ? .5 + _random.nextDouble() * 1.6
        : 5 + _random.nextDouble() * 5,
    phase: _random.nextDouble() * 6.28,
    speed: .6 + _random.nextDouble() * 1.8,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _time.stop();
    } else if (!_time.isAnimating) {
      _time.repeat().ignore();
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF070B1C),
    body: LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (tap) {
          HapticFeedback.lightImpact().ignore();
          setState(
            () => _own.add(
              _star(
                Offset(
                  tap.localPosition.dx / constraints.maxWidth,
                  tap.localPosition.dy / constraints.maxHeight,
                ),
              ),
            ),
          );
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _Sky(_time, _stars, _own)),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FloatingIconButton(
                      icon: Icons.arrow_back_rounded,
                      label: 'Back',
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const Spacer(),
                    Text(
                      '星',
                      style: Theme.of(context).textTheme.displayLarge
                          ?.copyWith(color: Colors.white),
                    ),
                    Text(
                      _own.length < 10
                          ? 'Hoshi is Japanese for star. Tap the sky.'
                          : '${_own.length} stars of your own. '
                                'That is a constellation.',
                      style: Theme.of(context).textTheme.bodyLarge
                          ?.copyWith(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

typedef _Star = ({Offset at, double size, double phase, double speed});

class _Sky extends CustomPainter {
  _Sky(this.time, this.stars, this.own) : super(repaint: time);

  final AnimationController time;
  final List<_Star> stars;
  final List<_Star> own;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF070B1C), Color(0xFF1B2350), Color(0xFF4A3270)],
        ).createShader(Offset.zero & size),
    );
    final now = (time.lastElapsedDuration ?? Duration.zero).inMilliseconds;
    final seconds = now / 1000;
    final paint = Paint();
    for (final star in stars) {
      final glow = .55 + .45 * math.sin(seconds * star.speed + star.phase);
      canvas.drawCircle(
        star.at.scale(size.width, size.height),
        star.size,
        paint..color = Colors.white.withValues(alpha: glow),
      );
    }
    final lines = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1;
    for (var i = 1; i < own.length; i++) {
      canvas.drawLine(
        own[i - 1].at.scale(size.width, size.height),
        own[i].at.scale(size.width, size.height),
        lines,
      );
    }
    for (final star in own) {
      canvas
        ..save()
        ..translate(star.at.dx * size.width, star.at.dy * size.height)
        ..rotate(star.phase + seconds * .3 * star.speed)
        ..drawPath(
          const StarBorder(
            innerRadiusRatio: .45,
            pointRounding: .3,
          ).getOuterPath(
            Rect.fromCircle(center: Offset.zero, radius: star.size),
          ),
          paint..color = const Color(0xFFFFD66B),
        )
        ..restore();
    }
    // One falls every seven seconds, each time somewhere else.
    final fall = seconds % 7;
    if (fall < .9) {
      final random = math.Random(seconds ~/ 7);
      final from = Offset(
        size.width * (.3 + random.nextDouble() * .7),
        size.height * random.nextDouble() * .4,
      );
      final way = Offset(-size.width * .5, size.height * .28);
      final head = from + way * (fall / .9);
      final tail = from + way * math.max(0, fall / .9 - .25);
      canvas.drawLine(
        tail,
        head,
        Paint()
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 1 - fall),
              Colors.white10,
            ],
          ).createShader(Rect.fromPoints(tail, head)),
      );
    }
  }

  @override
  bool shouldRepaint(_Sky old) => true;
}
