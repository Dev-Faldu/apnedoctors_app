import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import 'her.dart';

/// The paintings of her space, in Kalighat pop: ink outlines heavier on one side, painted white dots, the lotus's
/// rose and haldi leading. Everything keeps a gentle life on the screen's clock; still with reduced motion.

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

/// The ring around her lotus: one petal for each day of her cycle, clockwise from the top. Period days she logged are
/// the lotus's red, the days since are rose, today glows haldi with a white dot, the days to come wait as outlines.
/// [open] brings the petals in one after another; [rippleAt] (seconds on [time]) sends a ring out from day 1 when she
/// logs a start.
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
  static double lotusFor(double size) => size * .62;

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
    final len = s * .085;
    final rp = s / 2 - len - 3;
    final w = math.min(2 * math.pi * rp / n * .34, len * .36);
    final today = r.todayPetal;

    // the soft disc and its painted white dots, between the lotus and the day petals
    final disc = _window(v, 0, .35);
    final rd = rp - 9;
    canvas.drawCircle(c, rd, Paint()..color = AdColors.pink.withValues(alpha: .16 * disc));
    const dots = 48;
    for (var i = 0; i < (dots * disc).ceil(); i++) {
      final a = -math.pi / 2 + i / dots * 2 * math.pi;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * (rd - 6), 1.9, Paint()..color = AdColors.white);
    }
    if (!tracking) return;

    // today's halo, breathing slowly behind its petal
    if (today != null) {
      final a = -math.pi / 2 + (today + .5) / n * 2 * math.pi;
      final at = c + Offset(math.cos(a), math.sin(a)) * (rp + len * .5);
      final pulse = reduced ? .5 : .5 + .5 * math.sin(t * 2 * math.pi / 2.6);
      final arrive = _window(v, .55, .45);
      canvas.drawCircle(
        at,
        len * (.7 + .18 * pulse) * arrive,
        Paint()..color = AdColors.haldi.withValues(alpha: (.22 + .14 * pulse) * arrive),
      );
    }

    for (var i = 0; i < n; i++) {
      final p = Curves.easeOutBack.transform(_window(v, .15 + i / n * .5, .3));
      if (p <= 0) continue;
      final a = -math.pi / 2 + (i + .5) / n * 2 * math.pi;
      final day = i + 1;
      final isToday = i == today;
      final past = today != null && i < today;
      final period = (past || isToday) && r.periodDays.contains(day);
      final fill = period
          ? AdColors.heart
          : isToday
          ? AdColors.haldi
          : past
          ? AdColors.pink.withValues(alpha: .55)
          : AdColors.paper;
      final grow = isToday ? 1.18 : 1.0;
      final path = _petal(len * p * grow, w * p * grow);
      canvas
        ..save()
        ..translate(c.dx + math.cos(a) * rp, c.dy + math.sin(a) * rp)
        ..rotate(a + math.pi / 2);
      canvas.drawPath(path, Paint()..color = fill);
      if (past || isToday) {
        canvas
          ..drawPath(path, _ink(1.1))
          // Kalighat: heavier down one side
          ..drawPath(
            Path()
              ..moveTo(0, 0)
              ..cubicTo(
                w * p * grow,
                -len * p * grow * .25,
                w * .8 * p * grow,
                -len * p * grow * .8,
                0,
                -len * p * grow,
              ),
            _ink(2),
          );
      } else {
        canvas.drawPath(path, _ink(1.2, AdColors.fieldBorder));
      }
      if (isToday) {
        canvas.drawCircle(Offset(0, -len * p * grow * .5), math.max(1.6, w * .32), Paint()..color = AdColors.white);
      }
      canvas.restore();
    }

    // a start just logged: a ring of haldi goes out from day 1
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

/// The colour a feeling takes when she picks it.
Color feelingColor(Feeling f) => switch (f) {
  Feeling.energetic => AdColors.haldi,
  Feeling.calm => AdColors.green,
  Feeling.cramps => AdColors.heart,
  Feeling.low => AdColors.indigo,
  Feeling.acne => AdColors.pink,
  Feeling.cantSleep => AdColors.indigo,
};

/// A feeling, drawn: a sun (energetic), a still wave (calm), a knot (cramps), a cloud with a drop (low), three small
/// dots on a cheek (acne), a moon awake (can't sleep). When [on], it takes the feeling's colour and moves a little.
class FeelingMark extends StatelessWidget {
  const FeelingMark({super.key, required this.feeling, required this.on, required this.time, this.reduced = false});
  final Feeling feeling;
  final bool on;
  final ValueListenable<double> time;
  final bool reduced;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: const Size.square(26), painter: _FeelingPainter(feeling, on, time, reduced)),
  );
}

class _FeelingPainter extends CustomPainter {
  _FeelingPainter(this.f, this.on, this.time, this.reduced) : super(repaint: reduced || !on ? null : time);
  final Feeling f;
  final bool on;
  final ValueListenable<double> time;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final t = reduced || !on ? 0.0 : time.value;
    final ink = _ink(1.8);
    final tint = Paint()..color = on ? feelingColor(f) : AdColors.white;
    switch (f) {
      case Feeling.energetic:
        // a sun whose rays turn slowly
        canvas
          ..drawCircle(const Offset(12, 12), 4.6, tint)
          ..drawCircle(const Offset(12, 12), 4.6, ink);
        for (var i = 0; i < 8; i++) {
          final a = i / 8 * 2 * math.pi + t * .6;
          final d = Offset(math.cos(a), math.sin(a));
          canvas.drawLine(const Offset(12, 12) + d * 7.2, const Offset(12, 12) + d * 9.8, ink);
        }
      case Feeling.calm:
        // two still waves, drifting a little
        final dx = math.sin(t * 2 * math.pi / 3.2) * .8;
        for (final y in [9.5, 14.5]) {
          canvas.drawPath(
            Path()
              ..moveTo(3 + dx, y)
              ..quadraticBezierTo(7.5 + dx, y - 3, 12 + dx, y)
              ..quadraticBezierTo(16.5 + dx, y + 3, 21 + dx, y),
            ink,
          );
        }
      case Feeling.cramps:
        // a knot that tightens and lets go
        final k = 1 + math.sin(t * 2 * math.pi / 1.8) * .06;
        canvas
          ..save()
          ..translate(12, 12)
          ..scale(k)
          ..translate(-12, -12)
          ..drawCircle(const Offset(12, 12), 8, tint)
          ..drawPath(
            Path()
              ..moveTo(12, 12)
              ..quadraticBezierTo(15, 9, 12, 7.5)
              ..quadraticBezierTo(7.5, 7, 7.5, 12)
              ..quadraticBezierTo(8, 17, 13, 16.5)
              ..quadraticBezierTo(18, 15.5, 17, 10),
            ink,
          )
          ..drawCircle(const Offset(12, 12), 8, ink)
          ..restore();
      case Feeling.low:
        // a cloud, and a drop that falls
        final fall = (t / 2.2) % 1;
        final cloud = Path()
          ..moveTo(6, 13)
          ..arcToPoint(const Offset(9, 7.5), radius: const Radius.circular(3.4))
          ..arcToPoint(const Offset(16, 7.8), radius: const Radius.circular(4.2))
          ..arcToPoint(const Offset(18.5, 13), radius: const Radius.circular(3))
          ..close();
        canvas
          ..drawPath(cloud, tint)
          ..drawPath(cloud, ink);
        final y = 16 + fall * 4;
        canvas.drawLine(Offset(12, y), Offset(12, y + 2), ink);
      case Feeling.acne:
        // a cheek's curve and three small dots
        canvas
          ..drawCircle(const Offset(12, 12), 8.5, tint)
          ..drawCircle(const Offset(12, 12), 8.5, ink);
        final pop = 1.3 + math.sin(t * 2 * math.pi / 2.4).abs() * .3;
        for (final o in const [Offset(9, 10), Offset(14.5, 11.5), Offset(11, 15)]) {
          canvas.drawCircle(o, pop, Paint()..color = AdColors.ink);
        }
      case Feeling.cantSleep:
        // a crescent moon with one eye open, blinking
        final moon = Path()
          ..moveTo(15.5, 4.5)
          ..arcToPoint(const Offset(15.5, 19.5), radius: const Radius.circular(8), largeArc: true, clockwise: false)
          ..arcToPoint(const Offset(15.5, 4.5), radius: const Radius.circular(6.4))
          ..close();
        canvas
          ..drawPath(moon, tint)
          ..drawPath(moon, ink);
        final blink = reduced || !on ? 1.0 : ((t % 3.4) < .14 ? .15 : 1.0);
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(9.5, 12), width: 2.8, height: 2.8 * blink),
          Paint()..color = AdColors.ink,
        );
    }
  }

  @override
  bool shouldRepaint(_FeelingPainter old) => old.f != f || old.on != on || old.reduced != reduced;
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
