import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/brand/living_a.dart';
import '../../core/theme/tokens.dart';
import 'today.dart';

/// The aura: Today's light. Big soft glows in India's colours drift slowly across the screen, a fine film grain over
/// them, and a few mirror-work (shisha) sparkles catch the light. Each part of India's day has its own colours: dawn's
/// peach and rose, day's haldi and cream, dusk's vermilion, rani pink and marigold, night's jamun and indigo with one
/// gold glow. Still with reduced motion.

/// The colours of a part of the day: the ground, the glows, and how strongly they glow.
({Color ground, List<Color> glows, double glow}) auraOf(DayPhase p) => switch (p) {
  // first light: cream warming into peach and rose, a haldi sun rising low
  DayPhase.dawn => (
    ground: AdColors.cream,
    glows: const [AdColors.peach, AdColors.pink, AdColors.haldi, AdColors.rani, AdColors.peach],
    glow: .8,
  ),
  // full day: a clean pale sky, the haldi sun high on the right, a little peach warmth below
  DayPhase.day => (
    ground: AdColors.paper,
    glows: const [AdColors.mist, AdColors.haldi, AdColors.mist, AdColors.peach, AdColors.cream],
    glow: .85,
  ),
  // dusk: the sky on fire, vermilion into rani and marigold, jamun creeping in
  DayPhase.dusk => (
    ground: AdColors.vermilion,
    glows: const [AdColors.rani, AdColors.marigold, AdColors.jamun, AdColors.haldi, AdColors.jamun],
    glow: .9,
  ),
  // night: deep and quiet, jamun and indigo, a single rani glow low down, stars
  DayPhase.night => (
    ground: AdColors.night,
    glows: const [AdColors.jamun, AdColors.cardIndigo, AdColors.jamun, AdColors.rani, AdColors.jamun],
    glow: .62,
  ),
};

/// Whether words sit on a dark aura (white words) or a light one (ink words).
bool darkAura(DayPhase p) => p == DayPhase.dusk || p == DayPhase.night;

class AuraField extends StatelessWidget {
  const AuraField({super.key, required this.phase, required this.time, this.reduced = false, this.sparkles = true});
  final DayPhase phase;
  final ValueListenable<double> time;
  final bool reduced;
  final bool sparkles;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _AuraPainter(phase, time, reduced, sparkles)),
    ),
  );
}

class _AuraPainter extends CustomPainter {
  _AuraPainter(this.phase, this.time, this.reduced, this.sparkles) : super(repaint: reduced ? null : time);
  final DayPhase phase;
  final ValueListenable<double> time;
  final bool reduced;
  final bool sparkles;

  // each glow: where it rests (fractions), how far it wanders, how big, its own slow pace
  static const _glows = [
    (.15, .12, .18, .95, 21.0),
    (.92, .22, .16, .85, 27.0),
    (.55, .48, .2, 1.05, 33.0),
    (.05, .7, .14, .8, 25.0),
    (.85, .82, .18, .9, 29.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = reduced ? 0.0 : time.value;
    final a = auraOf(phase);
    canvas.drawRect(Offset.zero & size, Paint()..color = a.ground);
    final d = math.max(size.width, size.height);
    for (var i = 0; i < _glows.length; i++) {
      final (x, y, wander, r, period) = _glows[i];
      final w = 2 * math.pi * t / period;
      final c = Offset(
        size.width * (x + wander * math.sin(w + i)),
        size.height * (y + wander * .6 * math.cos(w * .8 + i * 1.7)),
      );
      final radius = d * r * (.62 + .06 * math.sin(w * 1.3 + i));
      final colour = a.glows[i % a.glows.length];
      canvas.drawCircle(
        c,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              colour.withValues(alpha: a.glow),
              colour.withValues(alpha: .38 * a.glow),
              colour.withValues(alpha: 0),
            ],
            stops: const [0, .45, 1],
          ).createShader(Rect.fromCircle(center: c, radius: radius)),
      );
    }
    // film grain, the same every frame
    final g = math.Random(9);
    final dark = darkAura(phase);
    for (var i = 0; i < 900; i++) {
      canvas.drawCircle(
        Offset(g.nextDouble() * size.width, g.nextDouble() * size.height),
        .45 + g.nextDouble() * .5,
        Paint()..color = (i.isEven ? AdColors.white : AdColors.ink).withValues(alpha: dark ? .07 : .05),
      );
    }
    if (phase == DayPhase.night) {
      // stars: fine points of light across the upper sky, each breathing at its own pace
      final st = math.Random(5);
      for (var i = 0; i < 46; i++) {
        final p = Offset(st.nextDouble() * size.width, st.nextDouble() * size.height * .55);
        final k = reduced ? .7 : .45 + .55 * math.sin(t * (.6 + st.nextDouble()) + i).abs();
        canvas.drawCircle(p, .6 + st.nextDouble() * 1.1, Paint()..color = AdColors.white.withValues(alpha: .75 * k));
      }
    }
    if (!sparkles) return;
    // mirror-work sparkles: small diamonds that catch the light and let it go
    final s = math.Random(21);
    for (var i = 0; i < 14; i++) {
      final p = Offset(s.nextDouble() * size.width, s.nextDouble() * size.height * .62);
      final phaseOff = s.nextDouble() * 6;
      final glint = reduced
          ? (i % 3 == 0 ? .8 : 0.0)
          : math.pow(math.max(0, math.sin(t * .9 + phaseOff)), 6).toDouble();
      if (glint < .02) continue;
      paintSparkle(canvas, p, 3 + 5 * glint, AdColors.white.withValues(alpha: .9 * glint));
    }
  }

  @override
  bool shouldRepaint(_AuraPainter old) => old.phase != phase || old.reduced != reduced;
}

/// A four-pointed glint, like light on a shisha mirror.
void paintSparkle(Canvas canvas, Offset c, double r, Color colour) {
  final p = Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx + r * .14, c.dy - r * .14, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx + r * .14, c.dy + r * .14, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx - r * .14, c.dy + r * .14, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx - r * .14, c.dy - r * .14, c.dx, c.dy - r)
    ..close();
  canvas.drawPath(p, Paint()..color = colour);
}

/// Sparkles drawn round a word: a few glints that twinkle in turn.
class Sparkles extends StatelessWidget {
  const Sparkles({super.key, required this.time, required this.colour, this.reduced = false});
  final ValueListenable<double> time;
  final Color colour;
  final bool reduced;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: CustomPaint(size: Size.infinite, painter: _SparklesPainter(time, colour, reduced)),
    ),
  );
}

class _SparklesPainter extends CustomPainter {
  _SparklesPainter(this.time, this.colour, this.reduced) : super(repaint: reduced ? null : time);
  final ValueListenable<double> time;
  final Color colour;
  final bool reduced;

  static const _spots = [(.02, .1, 9.0), (.96, .0, 12.0), (.88, .95, 7.0), (.4, -.05, 6.0)];

  @override
  void paint(Canvas canvas, Size size) {
    final t = reduced ? 0.0 : time.value;
    for (var i = 0; i < _spots.length; i++) {
      final (x, y, r) = _spots[i];
      final k = reduced ? 1.0 : .55 + .45 * (.5 + .5 * math.sin(t * 2.2 + i * 1.9));
      paintSparkle(canvas, Offset(size.width * x, size.height * y), r * k, colour.withValues(alpha: .4 + .6 * k));
    }
  }

  @override
  bool shouldRepaint(_SparklesPainter old) => old.colour != colour || old.reduced != reduced;
}

/// The Ask orb, as an AI should look: a sphere of swirling folk colours (vermilion, rani, haldi, jamun) turning
/// slowly, a soft light on its shoulder, a glow that breathes; the a in white at its heart. Still with reduced motion.
class AuraOrb extends StatelessWidget {
  const AuraOrb({super.key, required this.time, this.size = 64, this.reduced = false});
  final ValueListenable<double> time;
  final double size;
  final bool reduced;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: _OrbPainter(time, reduced)),
  );
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.time, this.reduced) : super(repaint: reduced ? null : time);
  final ValueListenable<double> time;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final t = reduced ? 0.0 : time.value;
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final breathe = .5 + .5 * math.sin(t * 2 * math.pi / 3.4);
    // the glow
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AdColors.rani.withValues(alpha: .35 + .15 * breathe),
            AdColors.rani.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final core = r * .74;
    final sphere = Rect.fromCircle(center: c, radius: core);
    // the swirl
    canvas.drawCircle(
      c,
      core,
      Paint()
        ..shader = SweepGradient(
          colors: const [
            AdColors.vermilion,
            AdColors.rani,
            AdColors.jamun,
            AdColors.marigold,
            AdColors.haldi,
            AdColors.vermilion,
          ],
          transform: GradientRotation(t * .8),
        ).createShader(sphere),
    );
    // depth: darker at the rim, light on the shoulder
    canvas
      ..drawCircle(
        c,
        core,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.35, -.4),
            colors: [
              AdColors.white.withValues(alpha: .45),
              AdColors.white.withValues(alpha: 0),
              AdColors.ink.withValues(alpha: .35),
            ],
            stops: const [0, .45, 1],
          ).createShader(sphere),
      )
      ..drawCircle(
        c,
        core,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = AdColors.white.withValues(alpha: .5),
      );
    // the a, in white
    final s = core * 1.15 / AShape.bounds.width;
    canvas
      ..save()
      ..translate(c.dx - core * .07, c.dy + core * .02)
      ..scale(s);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AShape.stroke
      ..strokeCap = StrokeCap.round
      ..color = AdColors.white;
    canvas
      ..drawCircle(Offset.zero, AShape.bowlRadius, stroke)
      ..drawPath(AShape.stem, stroke)
      ..drawCircle(const Offset(-AShape.eyeDx, AShape.eyeY), AShape.eyeRadius, Paint()..color = AdColors.white)
      ..drawCircle(const Offset(AShape.eyeDx, AShape.eyeY), AShape.eyeRadius, Paint()..color = AdColors.white)
      ..restore();
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.reduced != reduced;
}

/// The way in, at the end of setup: the screen goes to night and a rangoli draws itself in gold light round the a (an
/// eight-fold lotus, eight more petals between, two rings of dots). Then it opens from its heart like a portal: a ring
/// of gold light grows outwards, mirror-work sparkles flying off it, and inside the ring is Today itself, already
/// rising. [p] runs 0 → 1 over the whole way in. Tap to skip.
class AuraEntrance extends StatelessWidget {
  const AuraEntrance({super.key, required this.progress, required this.phase, this.onSkip});
  final Animation<double> progress;
  final DayPhase phase;
  final VoidCallback? onSkip;

  /// Where in [progress] the portal starts to open; Today starts rising then.
  static const opens = .56;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: progress,
    builder: (context, _) {
      final p = progress.value;
      if (p >= 1) return const SizedBox.shrink();
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSkip,
        child: ExcludeSemantics(
          child: CustomPaint(size: Size.infinite, painter: _EntrancePainter(p, phase)),
        ),
      );
    },
  );
}

double _w(double v, double a, double b) => ((v - a) / (b - a)).clamp(0.0, 1.0);

class _EntrancePainter extends CustomPainter {
  _EntrancePainter(this.p, this.phase);
  final double p;
  final DayPhase phase;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero) - Offset(0, size.height * .04);
    final s = math.min(size.width, size.height) * .36;
    final far = math.sqrt(size.width * size.width + size.height * size.height);
    // night falls first; then the portal opens from the lotus's heart, and Today shows through it
    final open = Curves.easeInOutCubic.transform(_w(p, AuraEntrance.opens, 1));
    final night = _w(p, 0, .08);
    final R = open * far * 1.05;
    final veil = Paint()..color = AdColors.paper.withValues(alpha: night);
    if (R <= 0) {
      canvas.drawRect(Offset.zero & size, veil);
    } else {
      // a soft edge, so the night melts into Today rather than being cut
      veil.shader = RadialGradient(
        colors: [AdColors.paper.withValues(alpha: 0), AdColors.paper.withValues(alpha: 0), AdColors.paper],
        stops: const [0, .78, 1],
      ).createShader(Rect.fromCircle(center: c, radius: R));
      canvas.drawRect(Offset.zero & size, veil);
      // the rim of the portal: a ring of gold light, brightest as it leaves the lotus
      final rim = (1 - open) * math.min(1, open * 8);
      if (rim > 0) {
        final ringR = R * .9;
        canvas
          ..drawCircle(
            c,
            ringR,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 18
              ..color = AdColors.haldi.withValues(alpha: .35 * rim)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
          )
          ..drawCircle(
            c,
            ringR,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.2
              ..color = AdColors.vermilion.withValues(alpha: .9 * rim),
          );
        // mirror-work sparkles riding the rim
        final r = math.Random(3);
        for (var i = 0; i < 28; i++) {
          final ang = r.nextDouble() * 2 * math.pi;
          final dist = ringR * (.9 + r.nextDouble() * .25);
          paintSparkle(
            canvas,
            c + Offset(math.cos(ang), math.sin(ang)) * dist,
            3 + r.nextDouble() * 6,
            AdColors.haldi.withValues(alpha: .9 * rim),
          );
        }
      }
    }
    final draw = Curves.easeInOutCubic.transform(_w(p, .08, .52));
    final fade = 1 - Curves.easeInCubic.transform(_w(p, AuraEntrance.opens, AuraEntrance.opens + .2));
    if (fade <= 0) return;
    // the rangoli swells a little as it lets go, as if breathing out
    final swell = 1 + .18 * Curves.easeOutCubic.transform(_w(p, AuraEntrance.opens, 1));
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(swell)
      // and turns slowly the whole time, so even its pause is alive
      ..rotate(.42 * p)
      ..translate(-c.dx, -c.dy);
    final gold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4
      ..color = AdColors.vermilion.withValues(alpha: fade);
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 8
      ..color = AdColors.haldi.withValues(alpha: .22 * fade);
    // the lotus: eight petals, then eight more between them, drawn stroke by stroke
    for (final (n, len, off, from) in [(8, 1.0, 0.0, 0.0), (8, .7, math.pi / 8, .35)]) {
      for (var i = 0; i < n; i++) {
        final k = _w(draw, from + i / n * .4, from + i / n * .4 + .3);
        if (k <= 0) continue;
        final ang = -math.pi / 2 + off + i / n * 2 * math.pi;
        final petal = Path()
          ..moveTo(0, 0)
          ..cubicTo(s * .22 * len, -s * .3 * len, s * .14 * len, -s * .78 * len, 0, -s * len)
          ..cubicTo(-s * .14 * len, -s * .78 * len, -s * .22 * len, -s * .3 * len, 0, 0);
        final m = petal.computeMetrics().first;
        final part = m.extractPath(0, m.length * k);
        canvas
          ..save()
          ..translate(c.dx, c.dy)
          ..rotate(ang + math.pi / 2)
          ..drawPath(part, glow)
          ..drawPath(part, gold)
          ..restore();
      }
    }
    // the rings of dots, arriving round the circle
    for (final (ring, count, from) in [(1.12, 36, .45), (1.3, 48, .6)]) {
      final k = _w(draw, from, from + .35);
      for (var i = 0; i < (count * k).floor(); i++) {
        final ang = -math.pi / 2 + i / count * 2 * math.pi;
        canvas.drawCircle(
          c + Offset(math.cos(ang), math.sin(ang)) * s * ring,
          2.2,
          Paint()..color = AdColors.haldi.withValues(alpha: fade),
        );
      }
    }
    // the a at the heart, glowing
    final heart = Curves.easeOutBack.transform(_w(p, .18, .42));
    if (heart > 0) {
      canvas.drawCircle(c, s * .34 * heart, Paint()..color = AdColors.haldi.withValues(alpha: .16 * fade));
      final k = s * .46 * heart / AShape.bounds.width;
      canvas
        ..save()
        ..translate(c.dx - s * .02, c.dy)
        ..scale(k);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = AShape.stroke
        ..strokeCap = StrokeCap.round
        ..color = AdColors.vermilion.withValues(alpha: fade);
      canvas
        ..drawCircle(Offset.zero, AShape.bowlRadius, stroke)
        ..drawPath(AShape.stem, stroke)
        ..drawCircle(
          const Offset(-AShape.eyeDx, AShape.eyeY),
          AShape.eyeRadius,
          Paint()..color = AdColors.ink.withValues(alpha: fade),
        )
        ..drawCircle(
          const Offset(AShape.eyeDx, AShape.eyeY),
          AShape.eyeRadius,
          Paint()..color = AdColors.ink.withValues(alpha: fade),
        )
        ..restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EntrancePainter old) => old.p != p || old.phase != phase;
}
