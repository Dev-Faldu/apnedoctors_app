import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/brand/living_a.dart';
import '../../core/theme/tokens.dart';
import 'today.dart';

Paint _ink(double w, [Color c = AdColors.ink]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = c;

/// India's sky right now, painted: dawn's peach, day's haldi, dusk's vermilion, night's indigo with stars. A Kalighat
/// sun (an ink-ringed haldi disc in a turning ring of white dots) or a crescent moon travels its arc by the hour;
/// painted clouds drift by day.
class Sky extends StatelessWidget {
  const Sky({super.key, required this.phase, required this.hour, required this.time, this.reduced = false});
  final DayPhase phase;

  /// Hours since midnight in India, with fractions (21.5 is 9:30 pm).
  final double hour;
  final ValueListenable<double> time;
  final bool reduced;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.infinite, painter: _SkyPainter(phase, hour, time, reduced)),
  );
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.phase, this.hour, this.time, this.reduced) : super(repaint: reduced ? null : time);
  final DayPhase phase;
  final double hour;
  final ValueListenable<double> time;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final t = reduced ? 0.0 : time.value;
    final rect = Offset.zero & size;
    final (top, bottom) = switch (phase) {
      DayPhase.dawn => (AdColors.skyDawnTop, AdColors.skyDawnBottom),
      DayPhase.day => (AdColors.skyDayTop, AdColors.paper),
      DayPhase.dusk => (AdColors.skyDuskTop, AdColors.skyDuskBottom),
      DayPhase.night => (AdColors.lockTop, AdColors.lockBottom),
    };
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(rect),
    );

    final night = phase == DayPhase.night;
    // the body's arc: the sun from 5 am to 8 pm, the moon from 8 pm to 5 am
    final u = night ? (((hour - 20) % 24) / 9).clamp(0.0, 1.0) : ((hour - 5) / 15).clamp(0.0, 1.0);
    // the arc stays in the upper sky, above the greeting
    final at = Offset(size.width * (.14 + .72 * u), size.height * (.34 - math.sin(math.pi * u) * .24));

    if (night) {
      final r = math.Random(5);
      for (var i = 0; i < 40; i++) {
        final p = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height * .8);
        final tw = i % 4 == 0 ? .4 + .6 * (.5 + .5 * math.sin(t * 1.6 + i)) : .75;
        canvas.drawCircle(p, .7 + r.nextDouble(), Paint()..color = AdColors.white.withValues(alpha: tw * .85));
      }
      final moon = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: at, radius: 22)),
        Path()..addOval(Rect.fromCircle(center: at + const Offset(10, -7), radius: 19)),
      );
      canvas
        ..drawCircle(at, 40, Paint()..color = AdColors.haldi.withValues(alpha: .1))
        ..drawPath(moon, Paint()..color = AdColors.haldi)
        ..drawPath(moon, _ink(1.6));
    } else {
      // the sun: a halo, a turning ring of white dots, an ink-ringed haldi disc
      canvas.drawCircle(at, 38, Paint()..color = AdColors.white.withValues(alpha: phase == DayPhase.dusk ? .12 : .3));
      for (var i = 0; i < 16; i++) {
        final a = i / 16 * 2 * math.pi + t * .15;
        canvas.drawCircle(at + Offset(math.cos(a), math.sin(a)) * 30, 1.8, Paint()..color = AdColors.white);
      }
      canvas
        ..drawCircle(at, 21, Paint()..color = phase == DayPhase.dusk ? AdColors.marigold : AdColors.haldi)
        ..drawCircle(at, 21, _ink(1.8))
        ..drawArc(Rect.fromCircle(center: at, radius: 21), -.3, 1.6, false, _ink(3.4));
      // painted clouds drifting by
      for (final (x0, y, s, period) in const [(.18, .26, 1.0, 60.0), (.72, .14, .8, 80.0)]) {
        final x = ((x0 + (reduced ? 0 : t / period)) % 1.3 - .15) * size.width;
        _cloud(canvas, Offset(x, size.height * y), 30 * s);
      }
    }
  }

  void _cloud(Canvas canvas, Offset c, double r) {
    final p = Path()
      ..addOval(Rect.fromCircle(center: c, radius: r * .6))
      ..addOval(Rect.fromCircle(center: c + Offset(r * .55, r * .12), radius: r * .45))
      ..addOval(Rect.fromCircle(center: c + Offset(-r * .55, r * .16), radius: r * .4))
      ..addRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(c.dx - r, c.dy, c.dx + r, c.dy + r * .5), Radius.circular(r * .25)),
      );
    canvas
      ..drawPath(p, Paint()..color = AdColors.white.withValues(alpha: .92))
      ..drawPath(
        Path()
          ..moveTo(c.dx - r, c.dy + r * .5)
          ..lineTo(c.dx + r, c.dy + r * .5),
        _ink(1.4, AdColors.ink.withValues(alpha: .35)),
      );
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.phase != phase || old.hour != hour || old.reduced != reduced;
}

/// The Ask orb: the a in white inside a vermilion orb, a slow ring in the four organ colours turning round it, a soft
/// glow. Still with reduced motion.
class AskOrb extends StatelessWidget {
  const AskOrb({super.key, required this.time, this.size = 64, this.reduced = false});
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

  static const _ring = [AdColors.heart, AdColors.indigo, AdColors.haldi, AdColors.green];

  @override
  void paint(Canvas canvas, Size size) {
    final t = reduced ? 0.0 : time.value;
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final breathe = 1 + math.sin(t * 2 * math.pi / 3.2) * .03;
    canvas.drawCircle(c, r * .98, Paint()..color = AdColors.haldi.withValues(alpha: .18 + .08 * math.sin(t * 2)));
    // the ring: four arcs, one per organ colour, turning slowly
    for (var i = 0; i < 4; i++) {
      final start = t * .7 + i * math.pi / 2;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * .86),
        start + .12,
        math.pi / 2 - .24,
        false,
        _ink(r * .1, _ring[i]),
      );
    }
    final core = r * .68 * breathe;
    canvas
      ..drawCircle(c, core, Paint()..color = AdColors.vermilion)
      ..drawCircle(c, core, _ink(1.6));
    // the a, in white
    final s = core * 1.3 / AShape.bounds.width;
    canvas
      ..save()
      ..translate(c.dx - core * .08, c.dy)
      ..scale(s);
    final stroke = _ink(AShape.stroke, AdColors.white);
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

/// A tab's icon, drawn: Today (a small sun over a line), Discover (a sparkle), Fam (two heads), Care (a heart with a
/// pulse). The tab you're on is filled vermilion.
class TabMark extends StatelessWidget {
  const TabMark({super.key, required this.index, required this.on});
  final int index;
  final bool on;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: const Size.square(26), painter: _TabPainter(index, on)),
  );
}

class _TabPainter extends CustomPainter {
  _TabPainter(this.index, this.on);
  final int index;
  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final ink = _ink(2, on ? AdColors.ink : AdColors.muted);
    final fill = Paint()..color = on ? AdColors.vermilion : AdColors.paperClear;
    switch (index) {
      case 0:
        canvas
          ..drawCircle(const Offset(12, 11), 5, fill)
          ..drawCircle(const Offset(12, 11), 5, ink)
          ..drawLine(const Offset(3, 20), const Offset(21, 20), ink);
        for (final a in [-2.4, -1.57, -.75]) {
          canvas.drawLine(
            const Offset(12, 11) + Offset(math.cos(a), math.sin(a)) * 7.5,
            const Offset(12, 11) + Offset(math.cos(a), math.sin(a)) * 9.5,
            ink,
          );
        }
      case 1:
        final star = Path()
          ..moveTo(12, 3)
          ..quadraticBezierTo(12, 12, 21, 12)
          ..quadraticBezierTo(12, 12, 12, 21)
          ..quadraticBezierTo(12, 12, 3, 12)
          ..quadraticBezierTo(12, 12, 12, 3)
          ..close();
        canvas
          ..drawPath(star, fill)
          ..drawPath(star, ink);
      case 3:
        canvas
          ..drawCircle(const Offset(8.5, 8), 3.2, fill)
          ..drawCircle(const Offset(8.5, 8), 3.2, ink)
          ..drawCircle(const Offset(16, 9.5), 2.6, ink)
          ..drawPath(
            Path()
              ..moveTo(3, 20)
              ..quadraticBezierTo(8.5, 11, 14, 20),
            ink,
          )
          ..drawPath(
            Path()
              ..moveTo(12, 20)
              ..quadraticBezierTo(16, 13, 21, 20),
            ink,
          );
      default:
        final heart = Path()
          ..moveTo(12, 20)
          ..cubicTo(3, 14, 3, 6, 8, 5.5)
          ..cubicTo(10, 5.3, 11.4, 6.5, 12, 8)
          ..cubicTo(12.6, 6.5, 14, 5.3, 16, 5.5)
          ..cubicTo(21, 6, 21, 14, 12, 20)
          ..close();
        canvas
          ..drawPath(heart, fill)
          ..drawPath(heart, ink)
          ..drawPath(
            Path()
              ..moveTo(6.5, 12)
              ..lineTo(9.5, 12)
              ..lineTo(11, 9.5)
              ..lineTo(13, 14.5)
              ..lineTo(14.5, 12)
              ..lineTo(17.5, 12),
            _ink(1.6, on ? AdColors.white : AdColors.muted),
          );
    }
  }

  @override
  bool shouldRepaint(_TabPainter old) => old.index != index || old.on != on;
}

/// The temple doors that open onto Today at the end of setup: two deep vermilion leaves with haldi studs, a white dot
/// border, ring handles and a marigold toran across the top. [open] runs 0 (closed) → 1 (swung wide); light pours
/// through the gap as they part.
class TempleDoors extends StatelessWidget {
  const TempleDoors({super.key, required this.open});
  final Animation<double> open;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: open,
        builder: (context, _) {
          final p = Curves.easeInOutCubic.transform(open.value.clamp(0.0, 1.0));
          if (p >= 1) return const SizedBox.shrink();
          return LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth / 2;
              Widget leaf(bool left) => Transform(
                alignment: left ? Alignment.centerLeft : Alignment.centerRight,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .0009)
                  ..rotateY((left ? 1 : -1) * p * 1.75),
                child: SizedBox(
                  width: w,
                  height: box.maxHeight,
                  child: CustomPaint(painter: _LeafPainter(left)),
                ),
              );
              return Stack(
                children: [
                  // light through the gap
                  Positioned.fill(
                    child: Opacity(
                      opacity: (math.sin(p * math.pi) * .9).clamp(0.0, 1.0),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            colors: [AdColors.haldi.withValues(alpha: .9), AdColors.haldi.withValues(alpha: 0)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(left: 0, top: 0, bottom: 0, child: leaf(true)),
                  Positioned(right: 0, top: 0, bottom: 0, child: leaf(false)),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 70,
                    child: Opacity(
                      opacity: (1 - p * 1.6).clamp(0.0, 1.0),
                      child: CustomPaint(painter: _ToranPainter()),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    ),
  );
}

class _LeafPainter extends CustomPainter {
  _LeafPainter(this.left);
  final bool left;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = AdColors.doorWood);
    // three carved panels, each with a white dot border and haldi studs
    final m = 18.0;
    final ph = (size.height - m * 4) / 3;
    for (var i = 0; i < 3; i++) {
      final panel = RRect.fromRectAndRadius(
        Rect.fromLTWH(m, m + i * (ph + m), size.width - m * 2, ph),
        const Radius.circular(14),
      );
      canvas
        ..drawRRect(panel, Paint()..color = AdColors.vermilion)
        ..drawRRect(panel, _ink(2));
      for (final mtr in (Path()..addRRect(panel.deflate(8))).computeMetrics()) {
        for (var d = 0.0; d < mtr.length; d += 9) {
          final tn = mtr.getTangentForOffset(d);
          if (tn != null) canvas.drawCircle(tn.position, 1.4, Paint()..color = AdColors.white.withValues(alpha: .85));
        }
      }
      final c = panel.center;
      for (final o in const [Offset(0, 0), Offset(-22, -22), Offset(22, -22), Offset(-22, 22), Offset(22, 22)]) {
        canvas
          ..drawCircle(c + o, 5, Paint()..color = AdColors.haldi)
          ..drawCircle(c + o, 5, _ink(1.2));
      }
    }
    // the ring handle near the meeting edge
    final hx = left ? size.width - 22 : 22.0;
    canvas
      ..drawCircle(Offset(hx, size.height / 2), 11, _ink(4, AdColors.haldi))
      ..drawCircle(Offset(hx, size.height / 2), 11, _ink(1.2))
      // the meeting edge, darker
      ..drawLine(Offset(left ? size.width - 1 : 1, 0), Offset(left ? size.width - 1 : 1, size.height), _ink(2.5));
  }

  @override
  bool shouldRepaint(_LeafPainter old) => old.left != left;
}

class _ToranPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final string = Path()
      ..moveTo(0, 12)
      ..quadraticBezierTo(size.width / 2, 40, size.width, 12);
    canvas.drawPath(string, _ink(2, AdColors.toranString));
    final m = string.computeMetrics().first;
    for (var i = 1; i < 14; i++) {
      final tn = m.getTangentForOffset(m.length * i / 14);
      if (tn == null) continue;
      final p = tn.position;
      if (i.isEven) {
        canvas
          ..drawCircle(p + const Offset(0, 9), 8, Paint()..color = AdColors.marigold)
          ..drawCircle(p + const Offset(0, 9), 8, _ink(1.2));
      } else {
        final leaf = Path()
          ..moveTo(p.dx, p.dy)
          ..quadraticBezierTo(p.dx + 7, p.dy + 12, p.dx, p.dy + 24)
          ..quadraticBezierTo(p.dx - 7, p.dy + 12, p.dx, p.dy)
          ..close();
        canvas
          ..drawPath(leaf, Paint()..color = AdColors.green)
          ..drawPath(leaf, _ink(1.2));
      }
    }
  }

  @override
  bool shouldRepaint(_ToranPainter old) => false;
}
