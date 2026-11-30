import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import 'her.dart';

/// The pictures of her space, in the app's one system: fine dots and lines on white, one colour per meaning (the
/// period in vermilion, her days in rani), no faces, no flowers. Everything keeps a gentle life on the screen's clock;
/// still with reduced motion.

double _window(double v, double from, double span) => ((v - from) / span).clamp(0.0, 1.0);

Paint _line(double w, Color color) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..color = color;

/// Her cycle as a ring of days, clockwise from the top: the days she bled are full vermilion dots, the days since are
/// rani, the days to come wait as faint dots, and today wears a fine ring that breathes. Her day sits big in the
/// middle. [open] lays the dots one after another; [rippleAt] (seconds on [time]) sends a ring out from day 1 when
/// she logs a start.
class CycleRing extends StatelessWidget {
  const CycleRing({
    super.key,
    required this.rhythm,
    required this.open,
    required this.time,
    required this.size,
    this.rippleAt,
    this.reduced = false,
    this.showDay = true,
  });

  final HerRhythm rhythm;
  final Animation<double> open;
  final ValueListenable<double> time;
  final double size;
  final double? rippleAt;
  final bool reduced;

  /// Her day, big in the middle (Today's small tile leaves it out: its number sits beside the ring).
  final bool showDay;

  @override
  Widget build(BuildContext context) {
    final day = rhythm.day;
    final centre = !showDay
        ? null
        : day == null || rhythm.mode == HerMode.noTracking
        ? AdIcon(AdGlyph.heart, size: size * .16, color: AdColors.raniText)
        : MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('DAY', style: KpType.sectionLabel.copyWith(color: AdColors.raniText)),
                SizedBox(height: size * .02),
                Text('$day', style: KpType.ringDay.copyWith(fontSize: size * .3)),
              ],
            ),
          );
    return Semantics(
      label: HerCopy.ringLabel(rhythm),
      image: true,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(size: Size.square(size), painter: _RingPainter(rhythm, open, time, rippleAt, reduced)),
            if (centre != null)
              AnimatedBuilder(
                animation: open,
                builder: (context, child) =>
                    Opacity(opacity: Curves.easeOut.transform(_window(open.value, .35, .4)), child: child),
                child: centre,
              ),
          ],
        ),
      ),
    );
  }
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
    final k = (s / 240).clamp(.5, 1.4); // dots drawn for a 240 ring, never too fine to see on a small one
    final v = open.value;
    final n = r.petals;
    final today = r.mode == HerMode.noTracking ? null : r.todayPetal;
    final rad = s / 2 - 14 * k;
    final small = s < 120;

    // a hairline track under the dots
    canvas.drawCircle(c, rad, _line(1.2 * k, AdColors.herBlush.withValues(alpha: _window(v, 0, .3))));

    for (var i = 0; i < n; i++) {
      final p = Curves.easeOutBack.transform(_window(v, .05 + i / n * .55, .25));
      if (p <= 0) continue;
      final a = -math.pi / 2 + (i + .5) / n * 2 * math.pi;
      final at = c + Offset(math.cos(a), math.sin(a)) * rad;
      final day = i + 1;
      final isToday = i == today;
      final past = today != null && i < today;
      final period = (past || isToday) && r.periodDays.contains(day);
      final (radius, colour) = period
          ? (6.0, AdColors.vermilion)
          : (past || isToday)
          ? (4.2, AdColors.rani)
          : (2.6, AdColors.herChalk.withValues(alpha: small ? .8 : .55));
      canvas.drawCircle(at, radius * k * p, Paint()..color = colour);
      if (isToday) {
        final breathe = reduced ? 0.0 : (math.sin(time.value * 2 * math.pi / 3.2) + 1) / 2;
        canvas.drawCircle(
          at,
          (small ? 9 : 11 + 1.5 * breathe) * k * p,
          _line((small ? 2 : 1.6) * k, AdColors.ink.withValues(alpha: .8)),
        );
      }
    }

    // a start just logged: a ring of red goes out from day 1
    final at = rippleAt;
    if (at != null && !reduced) {
      final e = ((time.value - at) / 1.3).clamp(0.0, 1.0);
      if (e > 0 && e < 1) {
        final a = -math.pi / 2 + .5 / n * 2 * math.pi;
        final from = c + Offset(math.cos(a), math.sin(a)) * rad;
        final q = Curves.easeOutCubic.transform(e);
        canvas.drawCircle(
          from,
          (8 + 34 * q) * k,
          _line(2.2 * (1 - q) * k, AdColors.vermilion.withValues(alpha: 1 - q)),
        );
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

/// Each feeling's icon, from the app's one set.
AdGlyph feelingGlyph(Feeling f) => switch (f) {
  Feeling.energetic => AdGlyph.sun,
  Feeling.calm => AdGlyph.waves,
  Feeling.cramps => AdGlyph.spiral,
  Feeling.low => AdGlyph.cloud,
  Feeling.acne => AdGlyph.dots,
  Feeling.cantSleep => AdGlyph.moon,
};

/// A feeling to pick: a round white chip lifted off the page with the feeling's icon. Picked, it takes the haldi of
/// a chosen thing with an ink edge, and [pop] (0 → 1) gives it a small, soft bounce.
class FeelingChip extends StatelessWidget {
  const FeelingChip({super.key, required this.feeling, required this.on, required this.pop, this.size = 58});
  final Feeling feeling;
  final bool on;
  final Animation<double> pop;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: pop,
      builder: (context, child) =>
          Transform.scale(scale: 1 + math.sin(pop.value * math.pi) * (1 - pop.value * .4) * .1, child: child),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? AdColors.tileOn : AdColors.white,
          border: Border.all(color: on ? AdColors.ink : AdColors.white, width: 2),
          boxShadow: on ? null : AdShadow.lift,
        ),
        child: AdIcon(feelingGlyph(feeling), size: size * .46, color: on ? AdColors.ink : AdColors.body),
      ),
    ),
  );
}

/// A drop, for the period buttons: the set's drop, in white.
class DropMark extends StatelessWidget {
  const DropMark({super.key});

  @override
  Widget build(BuildContext context) => const AdIcon(AdGlyph.drop, size: 20, color: AdColors.white, weight: 2);
}

/// Her safe circle: the set's shield, in her colour.
class SafeCircleMark extends StatelessWidget {
  const SafeCircleMark({super.key, this.size = 24});
  final double size;

  @override
  Widget build(BuildContext context) => AdIcon(AdGlyph.shield, size: size, color: AdColors.raniText);
}

/// A phone handset, for calling a helpline.
class CallMark extends StatelessWidget {
  const CallMark({super.key, this.color = AdColors.white});
  final Color color;

  @override
  Widget build(BuildContext context) => AdIcon(AdGlyph.phone, size: 22, color: color, weight: 1.9);
}

/// A small lock, beside "only you can see this".
class SmallLock extends StatelessWidget {
  const SmallLock({super.key, this.color = AdColors.raniText});
  final Color color;

  @override
  Widget build(BuildContext context) => AdIcon(AdGlyph.lock, size: 20, color: color);
}
