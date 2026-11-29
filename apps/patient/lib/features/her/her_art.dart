import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import 'her.dart';

/// The paintings of her space, in Kalighat pop: ink outlines heavier on one side, painted white dots, powder colours
/// that look laid by hand. Everything keeps a gentle life on the screen's clock; still with reduced motion.

double _window(double v, double from, double span) => ((v - from) / span).clamp(0.0, 1.0);

Paint _ink(double w, [Color color = AdColors.ink]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round
  ..color = color;

/// A petal from its base at the origin pointing up, [len] long and [w] wide at its widest.
Path _petal(double len, double w) => Path()
  ..moveTo(0, 0)
  ..cubicTo(w, -len * .25, w * .8, -len * .8, 0, -len)
  ..cubicTo(-w * .8, -len * .8, -w, -len * .25, 0, 0)
  ..close();

/// Fine grains of a darker and a lighter powder inside [path], the same every time for [seed] (rangoli powder).
void _powder(Canvas canvas, Path path, Rect box, int seed, Color dark, Color light) {
  final r = math.Random(seed);
  canvas
    ..save()
    ..clipPath(path);
  for (var i = 0; i < 22; i++) {
    final p = Offset(box.left + r.nextDouble() * box.width, box.top + r.nextDouble() * box.height);
    canvas.drawCircle(p, .45 + r.nextDouble() * .7, Paint()..color = i.isEven ? dark : light);
  }
  canvas.restore();
}

/// Dots along [path], [gap] apart (chalk laid down before the powder comes).
void _dotted(Canvas canvas, Path path, double gap, double radius, Color color) {
  final paint = Paint()..color = color;
  for (final m in path.computeMetrics()) {
    for (var d = 0.0; d < m.length; d += gap) {
      final t = m.getTangentForOffset(d);
      if (t != null) canvas.drawCircle(t.position, radius, paint);
    }
  }
}

/// A small clay diya with a flickering flame and its glow, standing upright at [base] (the bottom of the lamp).
void _diya(Canvas canvas, Offset base, double s, double t, bool reduced) {
  final flicker = reduced ? 1.0 : 1 + math.sin(t * 2 * math.pi / .9) * .06 + math.sin(t * 2 * math.pi / 1.7) * .05;
  final glow = reduced ? .5 : .5 + .5 * math.sin(t * 2 * math.pi / 2.6);
  final halo = base - Offset(0, s * .9);
  canvas.drawCircle(
    halo,
    s * (1.25 + .15 * glow),
    Paint()
      ..shader = RadialGradient(colors: [AdColors.haldi.withValues(alpha: .55), AdColors.haldi.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: halo, radius: s * 1.4)),
  );
  // the lamp
  final bowl = Path()
    ..moveTo(base.dx - s * .62, base.dy - s * .32)
    ..quadraticBezierTo(base.dx, base.dy + s * .3, base.dx + s * .62, base.dy - s * .32)
    ..lineTo(base.dx + s * .78, base.dy - s * .42)
    ..lineTo(base.dx - s * .62, base.dy - s * .32)
    ..close();
  canvas
    ..drawPath(bowl, Paint()..color = AdColors.marigold)
    ..drawPath(bowl, _ink(1.3));
  for (var i = -1; i <= 1; i++) {
    canvas.drawCircle(Offset(base.dx + i * s * .22, base.dy - s * .12), s * .06, Paint()..color = AdColors.white);
  }
  // the flame
  final fh = s * .95 * flicker, fw = s * .3;
  final f0 = Offset(base.dx, base.dy - s * .36);
  final flame = Path()
    ..moveTo(f0.dx, f0.dy)
    ..cubicTo(f0.dx + fw, f0.dy - fh * .25, f0.dx + fw * .45, f0.dy - fh * .7, f0.dx, f0.dy - fh)
    ..cubicTo(f0.dx - fw * .45, f0.dy - fh * .7, f0.dx - fw, f0.dy - fh * .25, f0.dx, f0.dy)
    ..close();
  canvas
    ..drawPath(flame, Paint()..color = AdColors.haldi)
    ..drawPath(flame, _ink(1.1))
    ..drawCircle(f0 - Offset(0, fh * .3), fw * .32, Paint()..color = AdColors.marigold);
}

/// Her cycle as an alpana: one petal for each day, clockwise from the top. The days she bled are laid in vermilion
/// powder, the days since in rose, the days to come wait as chalk dots, and a diya burns beside today's petal. An ink
/// dot border holds it all, a rose band of white dots sits round the lotus. [open] lays the petals one after another;
/// [rippleAt] (seconds on [time]) sends a ring out from day 1 when she logs a start.
class CycleRing extends StatelessWidget {
  const CycleRing({
    super.key,
    required this.rhythm,
    required this.open,
    required this.time,
    required this.size,
    this.rippleAt,
    this.reduced = false,
  });

  final HerRhythm rhythm;
  final Animation<double> open;
  final ValueListenable<double> time;
  final double size;
  final double? rippleAt;
  final bool reduced;

  /// Where the lotus sits inside the ring: its diameter for a ring of [size].
  static double lotusFor(double size) => size * .56;

  @override
  Widget build(BuildContext context) => Semantics(
    label: HerCopy.ringLabel(rhythm),
    image: true,
    excludeSemantics: true,
    child: CustomPaint(size: Size.square(size), painter: _RingPainter(rhythm, open, time, rippleAt, reduced)),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.r, this.open, this.time, this.rippleAt, this.reduced)
    : super(repaint: reduced ? open : Listenable.merge([open, time]));
  final HerRhythm r;
  final Animation<double> open;
  final ValueListenable<double> time;
  final double? rippleAt;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final t = reduced ? 0.0 : time.value;
    final v = open.value;
    final tracking = r.mode != HerMode.noTracking;
    final n = r.petals;
    final len = s * .1;
    final rp = s / 2 - len - 12;
    final w = math.min(2 * math.pi * rp / n * .36, len * .38);
    final today = r.todayPetal;

    // a warm glow behind everything
    final glow = _window(v, 0, .4);
    canvas.drawCircle(
      c,
      s / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AdColors.white.withValues(alpha: .9 * glow),
            AdColors.pink.withValues(alpha: .2 * glow),
            AdColors.pink.withValues(alpha: 0),
          ],
          stops: const [0, .64, 1],
        ).createShader(Rect.fromCircle(center: c, radius: s / 2)),
    );

    // the outer ink dot border, dots arriving round the circle, every sixth one vermilion
    const outer = 72;
    for (var i = 0; i < (outer * glow).ceil(); i++) {
      final a = -math.pi / 2 + i / outer * 2 * math.pi;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * (s / 2 - 4),
        i.isEven ? 1.6 : 1.05,
        Paint()..color = i % 6 == 0 ? AdColors.vermilion : AdColors.ink,
      );
    }

    // the rose band of white dots round the lotus
    final rd = rp - 9;
    canvas.drawCircle(c, rd, _ink(10, AdColors.pink.withValues(alpha: .4 * glow)));
    const band = 54;
    for (var i = 0; i < (band * glow).ceil(); i++) {
      final a = -math.pi / 2 + i / band * 2 * math.pi;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * rd, 1.8, Paint()..color = AdColors.white);
    }
    if (!tracking) return;

    for (var i = 0; i < n; i++) {
      final p = Curves.easeOutBack.transform(_window(v, .15 + i / n * .5, .3));
      if (p <= 0) continue;
      final a = -math.pi / 2 + (i + .5) / n * 2 * math.pi;
      final day = i + 1;
      final isToday = i == today;
      final past = today != null && i < today;
      final period = (past || isToday) && r.periodDays.contains(day);
      final grow = isToday ? 1.22 : 1.0;
      final pl = len * p * grow, pw = w * p * grow;
      final path = _petal(pl, pw);
      final box = Rect.fromLTRB(-pw, -pl, pw, 0);
      canvas
        ..save()
        ..translate(c.dx + math.cos(a) * rp, c.dy + math.sin(a) * rp)
        ..rotate(a + math.pi / 2);
      if (period || isToday || past) {
        final fill = period
            ? AdColors.heart
            : isToday
            ? AdColors.haldi
            : AdColors.pink;
        canvas.drawPath(path, Paint()..color = fill);
        _powder(
          canvas,
          path,
          box,
          day * 31 + 7,
          period ? AdColors.vermilion : AdColors.ink.withValues(alpha: .18),
          AdColors.white.withValues(alpha: .55),
        );
        canvas
          ..drawPath(path, _ink(1.1))
          // Kalighat: heavier down one side
          ..drawPath(
            Path()
              ..moveTo(0, 0)
              ..cubicTo(pw, -pl * .25, pw * .8, -pl * .8, 0, -pl),
            _ink(2.1),
          );
      } else {
        _dotted(canvas, path, 3.4, .95, AdColors.herChalk);
      }
      canvas.restore();
    }

    // today: a diya burns just outside its petal
    if (today != null) {
      final arrive = Curves.easeOutBack.transform(_window(v, .7, .3));
      if (arrive > 0) {
        final a = -math.pi / 2 + (today + .5) / n * 2 * math.pi;
        final at = c + Offset(math.cos(a), math.sin(a)) * (rp + len * 1.25 + 4);
        _diya(canvas, at + Offset(0, len * .32), len * .62 * arrive, t, reduced);
      }
    }

    // a start just logged: a ring of red goes out from day 1
    final at = rippleAt;
    if (at != null && !reduced) {
      final e = ((time.value - at) / 1.3).clamp(0.0, 1.0);
      if (e > 0 && e < 1) {
        final a = -math.pi / 2 + .5 / n * 2 * math.pi;
        final from = c + Offset(math.cos(a), math.sin(a)) * (rp + len * .5);
        final k = Curves.easeOutCubic.transform(e);
        canvas.drawCircle(from, len * (.6 + 2.6 * k), _ink(2.4 * (1 - k), AdColors.heart.withValues(alpha: 1 - k)));
      }
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.r.day != r.day ||
      old.r.petals != r.petals ||
      old.r.mode != r.mode ||
      !setEquals(old.r.periodDays, r.periodDays) ||
      old.rippleAt != rippleAt ||
      old.reduced != reduced;
}

/// A few loose petals drifting slowly through her space, never in the way. Still with reduced motion.
class DriftingPetals extends StatelessWidget {
  const DriftingPetals({super.key, required this.time, this.reduced = false});
  final ValueListenable<double> time;
  final bool reduced;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: CustomPaint(size: Size.infinite, painter: _DriftPainter(time, reduced)),
    ),
  );
}

class _DriftPainter extends CustomPainter {
  _DriftPainter(this.time, this.reduced) : super(repaint: reduced ? null : time);
  final ValueListenable<double> time;
  final bool reduced;

  // (start x, start y, seconds to cross, size, colour), as fractions of the area
  static const _petals = [
    (.1, .02, 17.0, 11.0, AdColors.pink),
    (.84, .06, 21.0, 9.0, AdColors.heart),
    (.58, .3, 19.0, 8.0, AdColors.haldi),
    (.94, .42, 23.0, 10.0, AdColors.pink),
    (.04, .5, 25.0, 8.0, AdColors.heart),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = reduced ? 0.0 : time.value;
    for (var i = 0; i < _petals.length; i++) {
      final (x0, y0, period, s, color) = _petals[i];
      final u = ((t / period) + i * .37) % 1;
      final x = (x0 + math.sin((u + i) * 2 * math.pi) * .04 + (reduced ? 0 : u * .1)) % 1 * size.width;
      final y = (y0 + (reduced ? 0 : u * .5)) % .6 * size.height;
      final fade = reduced ? 1.0 : math.sin(u * math.pi);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate((reduced ? .3 : u * 2 * math.pi) * (i.isEven ? 1 : -1) + i);
      final petal = _petal(s, s * .42).shift(Offset(0, s / 2));
      canvas
        ..drawPath(petal, Paint()..color = color.withValues(alpha: .6 * fade))
        ..drawPath(petal, _ink(.8, AdColors.ink.withValues(alpha: .4 * fade)))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_DriftPainter old) => old.reduced != reduced;
}

/// The colour a feeling takes when she picks it.
Color feelingColor(Feeling f) => switch (f) {
  Feeling.energetic => AdColors.haldi,
  Feeling.calm => AdColors.green,
  Feeling.cramps => AdColors.heart,
  Feeling.low => AdColors.indigo,
  Feeling.acne => AdColors.pink,
  Feeling.cantSleep => AdColors.indigo,
};

/// The folk colour softened to a pastel, for a picked sticker.
Color feelingPastel(Feeling f) => Color.alphaBlend(feelingColor(f).withValues(alpha: .5), AdColors.white);

/// A feeling as a die-cut sticker: its own shape (a sun, a pebble, a round, a cloud, a flower, a moon) with a thick
/// white border and a soft shadow, the feeling drawn in ink inside. Picked, it fills with its pastel and moves a
/// little; [pop] (0 → 1) is the bounce when it's stuck on.
class MoodSticker extends StatelessWidget {
  const MoodSticker({
    super.key,
    required this.feeling,
    required this.on,
    required this.time,
    required this.pop,
    this.size = 62,
    this.reduced = false,
  });
  final Feeling feeling;
  final bool on;
  final ValueListenable<double> time;
  final Animation<double> pop;
  final double size;
  final bool reduced;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: _StickerPainter(feeling, on, time, pop, reduced)),
  );
}

class _StickerPainter extends CustomPainter {
  _StickerPainter(this.f, this.on, this.time, this.pop, this.reduced)
    : super(repaint: reduced || !on ? pop : Listenable.merge([time, pop]));
  final Feeling f;
  final bool on;
  final ValueListenable<double> time;
  final Animation<double> pop;
  final bool reduced;

  /// The sticker's silhouette in a 64 box.
  Path _shape() {
    switch (f) {
      case Feeling.energetic:
        final p = Path();
        const n = 10;
        for (var i = 0; i <= n * 2; i++) {
          final a = -math.pi / 2 + i / (n * 2) * 2 * math.pi;
          final rr = i.isEven ? 29.0 : 23.5;
          final pt = const Offset(32, 32) + Offset(math.cos(a), math.sin(a)) * rr;
          i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
        }
        return p..close();
      case Feeling.calm:
        return Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(6, 10, 52, 44), const Radius.circular(22)));
      case Feeling.cramps:
        return Path()..addOval(const Rect.fromLTWH(6, 6, 52, 52));
      case Feeling.low:
        return Path()
          ..moveTo(13, 47)
          ..arcToPoint(const Offset(15, 28), radius: const Radius.circular(10))
          ..arcToPoint(const Offset(38, 16), radius: const Radius.circular(14))
          ..arcToPoint(const Offset(55, 30), radius: const Radius.circular(11))
          ..arcToPoint(const Offset(52, 47), radius: const Radius.circular(9))
          ..close();
      case Feeling.acne:
        var p = Path()..addOval(Rect.fromCircle(center: const Offset(32, 32), radius: 17));
        for (var i = 0; i < 6; i++) {
          final a = i / 6 * 2 * math.pi;
          p = Path.combine(
            PathOperation.union,
            p,
            Path()..addOval(
              Rect.fromCircle(center: const Offset(32, 32) + Offset(math.cos(a), math.sin(a)) * 14, radius: 12),
            ),
          );
        }
        return p;
      case Feeling.cantSleep:
        return Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: const Offset(30, 32), radius: 26)),
          Path()..addOval(Rect.fromCircle(center: const Offset(45, 24), radius: 19)),
        );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 64;
    final t = reduced || !on ? 0.0 : time.value;
    final bounce = reduced ? 0.0 : math.sin(pop.value * math.pi) * (1 - pop.value * .4);
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(1 + bounce * .16)
      ..rotate(bounce * -.14)
      ..translate(-size.width / 2, -size.height / 2)
      ..scale(k);
    final shape = _shape();
    // die-cut: a soft shadow, a thick white border, then the sticker
    canvas
      ..drawPath(
        shape.shift(const Offset(0, 2.5)),
        _ink(9, AdColors.stickerShadow)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      )
      ..drawPath(shape, _ink(8, AdColors.white))
      ..drawPath(
        shape,
        Paint()
          ..color = on ? feelingPastel(f) : Color.alphaBlend(feelingColor(f).withValues(alpha: .14), AdColors.herCream),
      )
      ..drawPath(shape, _ink(on ? 1.8 : 1.4, on ? AdColors.ink : AdColors.ink.withValues(alpha: .38)));
    final ink = _ink(2.4);
    switch (f) {
      case Feeling.energetic:
        canvas
          ..drawCircle(const Offset(32, 32), 10.5, Paint()..color = on ? AdColors.haldi : AdColors.white)
          ..drawCircle(const Offset(32, 32), 10.5, ink)
          ..save()
          ..translate(32, 32)
          ..rotate(math.sin(t * 1.4) * .12)
          ..drawArc(
            Rect.fromCenter(center: const Offset(-3.8, -1.6), width: 4, height: 4),
            math.pi,
            math.pi,
            false,
            _ink(1.7),
          )
          ..drawArc(
            Rect.fromCenter(center: const Offset(3.8, -1.6), width: 4, height: 4),
            math.pi,
            math.pi,
            false,
            _ink(1.7),
          )
          ..drawArc(Rect.fromCenter(center: const Offset(0, 2.6), width: 7, height: 5), 0, math.pi, false, _ink(1.7))
          ..restore();
      case Feeling.calm:
        final dx = math.sin(t * 2 * math.pi / 3.2) * 1.4;
        for (final y in [27.0, 37.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(16 + dx, y)
              ..quadraticBezierTo(24 + dx, y - 5, 32 + dx, y)
              ..quadraticBezierTo(40 + dx, y + 5, 48 + dx, y),
            ink,
          );
        }
      case Feeling.cramps:
        final sq = 1 + math.sin(t * 2 * math.pi / 1.8) * .06;
        canvas
          ..save()
          ..translate(32, 32)
          ..scale(sq)
          ..drawPath(
            Path()
              ..moveTo(0, 0)
              ..quadraticBezierTo(6, -6, 0, -9)
              ..quadraticBezierTo(-10, -10, -10, 0)
              ..quadraticBezierTo(-9, 11, 2, 10.5)
              ..quadraticBezierTo(13, 9, 12, -3),
            ink,
          )
          ..restore();
      case Feeling.low:
        final fall = (t / 2.2) % 1;
        final fall2 = (fall + .5) % 1;
        canvas
          ..drawLine(Offset(26, 50 + fall * 6), Offset(26, 53 + fall * 6), ink)
          ..drawLine(Offset(39, 50 + fall2 * 6), Offset(39, 53 + fall2 * 6), ink)
          ..drawCircle(const Offset(29, 33), 1.7, Paint()..color = AdColors.ink)
          ..drawCircle(const Offset(39, 33), 1.7, Paint()..color = AdColors.ink)
          ..drawArc(
            Rect.fromCenter(center: const Offset(34, 41.5), width: 8, height: 5),
            math.pi,
            math.pi,
            false,
            _ink(1.7),
          );
      case Feeling.acne:
        final dot = 2 + math.sin(t * 2 * math.pi / 2.4).abs() * .5;
        for (final o in const [Offset(26, 27), Offset(38, 30), Offset(30, 39)]) {
          canvas.drawCircle(o, dot, Paint()..color = AdColors.ink);
        }
      case Feeling.cantSleep:
        final blink = reduced || !on ? 1.0 : ((t % 3.4) < .14 ? .15 : 1.0);
        canvas
          ..drawOval(
            Rect.fromCenter(center: const Offset(17, 35), width: 6, height: 6 * blink),
            Paint()..color = AdColors.ink,
          )
          ..drawLine(const Offset(13, 29), const Offset(20.5, 28), _ink(1.7));
        final tw = 1 + math.sin(t * 2 * math.pi / 1.6) * .25;
        canvas
          ..save()
          ..translate(48, 48)
          ..scale(tw)
          ..drawLine(const Offset(-3.5, 0), const Offset(3.5, 0), _ink(1.7))
          ..drawLine(const Offset(0, -3.5), const Offset(0, 3.5), _ink(1.7))
          ..restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StickerPainter old) => old.f != f || old.on != on || old.reduced != reduced;
}

/// A tapered haldi brushstroke behind a word, like a highlighter laid by a painter's brush. [draw] (0 → 1) lays it.
class BrushStroke extends StatelessWidget {
  const BrushStroke({super.key, required this.draw});
  final Animation<double> draw;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: CustomPaint(size: Size.infinite, painter: _BrushPainter(draw)),
    ),
  );
}

class _BrushPainter extends CustomPainter {
  _BrushPainter(this.draw) : super(repaint: draw);
  final Animation<double> draw;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Curves.easeOutCubic.transform(draw.value);
    if (p <= 0) return;
    final w = size.width * p, h = size.height;
    final stroke = Path()
      ..moveTo(-2, h * .6)
      ..cubicTo(w * .3, h * .4, w * .7, h * .36, w + 3, h * .34)
      ..lineTo(w + 1, h * .66)
      ..cubicTo(w * .7, h * .74, w * .35, h * .88, -1, h * .92)
      ..close();
    canvas.drawPath(stroke, Paint()..color = AdColors.haldi.withValues(alpha: .6));
  }

  @override
  bool shouldRepaint(_BrushPainter old) => false;
}

/// A drop, for the period buttons: white, with a little shine.
class DropMark extends StatelessWidget {
  const DropMark({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: CustomPaint(size: Size(15, 19), painter: _DropPainter()),
  );
}

class _DropPainter extends CustomPainter {
  const _DropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 16, size.height / 20);
    final drop = Path()
      ..moveTo(8, 1)
      ..cubicTo(11, 6, 15, 9.5, 15, 13)
      ..arcToPoint(const Offset(1, 13), radius: const Radius.circular(7))
      ..cubicTo(1, 9.5, 5, 6, 8, 1)
      ..close();
    canvas
      ..drawPath(drop, Paint()..color = AdColors.white)
      ..drawLine(const Offset(5, 12), const Offset(5.6, 15), _ink(1.4, AdColors.vermilion));
  }

  @override
  bool shouldRepaint(_DropPainter old) => false;
}

/// Her safe circle: a ring of painted dots holding a small heart, the heart beating gently.
class SafeCircleMark extends StatelessWidget {
  const SafeCircleMark({super.key, required this.time, this.reduced = false, this.size = 26});
  final ValueListenable<double> time;
  final bool reduced;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: _SafePainter(time, reduced)),
  );
}

class _SafePainter extends CustomPainter {
  _SafePainter(this.time, this.reduced) : super(repaint: reduced ? null : time);
  final ValueListenable<double> time;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final t = reduced ? 0.0 : time.value;
    for (var i = 0; i < 8; i++) {
      final a = -math.pi / 2 + i / 8 * 2 * math.pi;
      canvas.drawCircle(
        const Offset(12, 12) + Offset(math.cos(a), math.sin(a)) * 9.5,
        1.7,
        Paint()..color = i.isEven ? AdColors.vermilion : AdColors.ink,
      );
    }
    final beat = 1 + math.max(0.0, math.sin(t * 2 * math.pi / 1.4)) * .1;
    canvas
      ..save()
      ..translate(12, 12.6)
      ..scale(beat);
    final heart = Path()
      ..moveTo(0, 4)
      ..cubicTo(-5.4, .4, -4.6, -4.6, -1.6, -4.2)
      ..cubicTo(-.6, -4, 0, -3, 0, -2.2)
      ..cubicTo(0, -3, .6, -4, 1.6, -4.2)
      ..cubicTo(4.6, -4.6, 5.4, .4, 0, 4)
      ..close();
    canvas
      ..drawPath(heart, Paint()..color = AdColors.heart)
      ..drawPath(heart, _ink(1.5))
      ..restore();
  }

  @override
  bool shouldRepaint(_SafePainter old) => old.reduced != reduced;
}

/// A phone handset, for calling a helpline.
class CallMark extends StatelessWidget {
  const CallMark({super.key, this.color = AdColors.white});
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: const Size.square(22), painter: _CallPainter(color)),
  );
}

class _CallPainter extends CustomPainter {
  _CallPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      Path()
        ..moveTo(6.6, 3.5)
        ..lineTo(9.4, 3.5)
        ..lineTo(10.6, 8.2)
        ..lineTo(8.4, 9.9)
        ..quadraticBezierTo(10, 13.6, 14.1, 15.6)
        ..lineTo(15.8, 13.4)
        ..lineTo(20.5, 14.6)
        ..lineTo(20.5, 17.4)
        ..quadraticBezierTo(20.5, 20.5, 17.4, 20.5)
        ..quadraticBezierTo(4.2, 19.6, 3.5, 6.6)
        ..quadraticBezierTo(3.5, 3.5, 6.6, 3.5)
        ..close(),
      _ink(1.9, color),
    );
  }

  @override
  bool shouldRepaint(_CallPainter old) => old.color != color;
}

/// A small lock, beside "only you can see this".
class SmallLock extends StatelessWidget {
  const SmallLock({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: CustomPaint(size: Size.square(20), painter: _LockPainter()),
  );
}

class _LockPainter extends CustomPainter {
  const _LockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final body = RRect.fromRectAndRadius(const Rect.fromLTWH(5, 11, 14, 10), const Radius.circular(2.5));
    canvas
      ..drawPath(
        Path()
          ..moveTo(7.5, 11)
          ..lineTo(7.5, 8)
          ..arcToPoint(const Offset(16.5, 8), radius: const Radius.circular(4.5))
          ..lineTo(16.5, 11),
        _ink(2),
      )
      ..drawRRect(body, Paint()..color = AdColors.heart)
      ..drawRRect(body, _ink(2))
      ..drawCircle(const Offset(12, 15.5), 1.5, Paint()..color = AdColors.white);
  }

  @override
  bool shouldRepaint(_LockPainter old) => false;
}
