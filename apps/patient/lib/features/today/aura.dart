import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/brand/living_a.dart';
import '../../core/theme/tokens.dart';
import 'today.dart';

/// The way in, at the end of setup: soft white, two rings of dots arrive round the a (vermilion, then haldi), turning
/// slowly. Then it opens from its heart like a portal: a fine vermilion ring with a haldi glow grows outwards, and
/// inside it is Today itself, already rising. [p] runs 0 → 1 over the whole way in. Tap to skip.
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
    // the white veil falls first; then the portal opens from the a, and Today shows through it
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
      // the rim of the portal: a fine ring with a haldi glow, brightest as it leaves the a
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
      }
    }
    final draw = Curves.easeInOutCubic.transform(_w(p, .08, .52));
    final fade = 1 - Curves.easeInCubic.transform(_w(p, AuraEntrance.opens, AuraEntrance.opens + .2));
    if (fade <= 0) return;
    // the rings swell a little as they let go, as if breathing out
    final swell = 1 + .18 * Curves.easeOutCubic.transform(_w(p, AuraEntrance.opens, 1));
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(swell)
      // and turns slowly the whole time, so even its pause is alive
      ..rotate(.42 * p)
      ..translate(-c.dx, -c.dy);
    // two rings of dots arriving round the a, the same dots as her ring and every space's emblem
    for (final (ring, count, from, radius, colour) in [
      (.78, 28, 0.0, 3.2, AdColors.vermilion),
      (1.0, 40, .3, 2.2, AdColors.haldi),
    ]) {
      final k = _w(draw, from, from + .55);
      for (var i = 0; i < count; i++) {
        final d = Curves.easeOutBack.transform(_w(k, i / count * .7, i / count * .7 + .3));
        if (d <= 0) continue;
        final ang = -math.pi / 2 + i / count * 2 * math.pi;
        canvas.drawCircle(
          c + Offset(math.cos(ang), math.sin(ang)) * s * ring,
          radius * d,
          Paint()..color = colour.withValues(alpha: fade),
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
