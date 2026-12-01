import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/living_a.dart';
import 'meds.dart';

/// MD1: your day on a sun arc. One painted arc from waking to sleep; the a rides the outer orbit at now; the day's
/// moments sit on the inner arc as beads (taken: filled; due: a ring that breathes; later: haldi; still open after its
/// time: ink); the katori at the bottom holds what's been taken today. Tap a bead to look at that moment.
class SunArc extends StatelessWidget {
  const SunArc({
    super.key,
    required this.day,
    required this.moments,
    required this.now,
    required this.takenToday,
    required this.time,
    required this.onMoment,
    this.focus,
  });
  final MedDay day;
  final List<Moment> moments;
  final DateTime now;
  final int takenToday;
  final ValueListenable<double> time;
  final ValueChanged<Slot> onMoment;
  final Slot? focus;

  static const height = 212.0;

  /// Where a minute of the day sits on an arc of this size: 0 at waking (left), 1 at sleep (right).
  static double t(MedDay d, int minute) => ((minute - d.wake) / (d.sleep - d.wake)).clamp(0.0, 1.0);

  static Offset at(Size s, double t, {required bool outer}) {
    final a = math.pi * (1 - t);
    final rx = s.width / 2 - (outer ? 14 : 40);
    final ry = s.height - (outer ? 34 : 60);
    return Offset(s.width / 2 + rx * math.cos(a), s.height - 22 - ry * math.sin(a));
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final minute = istMinute(now);
    final awake = minute >= day.wake && minute <= day.sleep;
    final label = [
      for (final m in moments) '${MedCopy.meal(m.slot)} at ${MedCopy.time(m.minute)}: ${_stateWord(m.state)}',
    ].join('. ');
    return Semantics(
      label: label.isEmpty ? 'No medicines today' : label,
      container: true,
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, c) {
            final size = Size(c.maxWidth, height);
            final aPos = at(size, t(day, minute), outer: true);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: ValueListenableBuilder<double>(
                    valueListenable: time,
                    builder: (context, v, _) => CustomPaint(
                      painter: _ArcPainter(
                        day: day,
                        moments: moments,
                        takenToday: takenToday,
                        phase: reduced ? 0 : v,
                        focus: focus,
                      ),
                    ),
                  ),
                ),
                // the a, on the outer orbit at now (asleep before waking and after sleep)
                Positioned(
                  left: aPos.dx - 16,
                  top: aPos.dy - 16,
                  child: IgnorePointer(
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AdColors.white,
                        shape: BoxShape.circle,
                        boxShadow: AdShadow.lift,
                      ),
                      child: LivingA(mood: awake ? AMood.breathing : AMood.asleep, size: 22),
                    ),
                  ),
                ),
                for (final m in moments)
                  () {
                    final p = at(size, t(day, m.minute), outer: false);
                    return Positioned(
                      left: p.dx - 24,
                      top: p.dy - 24,
                      child: Semantics(
                        button: true,
                        label: '${MedCopy.meal(m.slot)}, ${MedCopy.time(m.minute)}',
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onMoment(m.slot);
                          },
                          child: const SizedBox.square(dimension: 48),
                        ),
                      ),
                    );
                  }(),
                // the moments' names under their beads
                for (final m in moments)
                  () {
                    final p = at(size, t(day, m.minute), outer: false);
                    return Positioned(
                      left: (p.dx - 44).clamp(0.0, size.width - 88),
                      top: p.dy + 16,
                      width: 88,
                      child: ExcludeSemantics(
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.3,
                          child: Text(
                            MedCopy.meal(m.slot),
                            textAlign: TextAlign.center,
                            style: KpType.label.copyWith(
                              color: m.slot == focus ? AdColors.ink : AdColors.muted,
                              fontWeight: m.slot == focus ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    );
                  }(),
              ],
            );
          },
        ),
      ),
    );
  }

  static String _stateWord(MomentState s) => switch (s) {
    MomentState.done => 'done',
    MomentState.due => 'due now',
    MomentState.later => 'later',
    MomentState.missed => 'still open',
    MomentState.upcoming => 'to come',
  };
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.day,
    required this.moments,
    required this.takenToday,
    required this.phase,
    required this.focus,
  });
  final MedDay day;
  final List<Moment> moments;
  final int takenToday;
  final double phase;
  final Slot? focus;

  Path _arc(Size s, {required bool outer}) {
    final p = Path();
    for (var i = 0; i <= 64; i++) {
      final o = SunArc.at(s, i / 64, outer: outer);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // the outer orbit: fine dots, like a painted border
    final dot = Paint()..color = AdColors.line;
    for (var i = 0; i <= 48; i++) {
      canvas.drawCircle(SunArc.at(size, i / 48, outer: true), 1.6, dot);
    }
    // the inner arc
    canvas.drawPath(
      _arc(size, outer: false),
      Paint()
        ..color = AdColors.cream
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
    // waking and sleep, as small marks at each end
    for (final e in [0.0, 1.0]) {
      canvas.drawCircle(
        SunArc.at(size, e, outer: false),
        4,
        Paint()..color = e == 0 ? AdColors.haldi : AdColors.indigo,
      );
    }
    // the moments
    for (final m in moments) {
      final c = SunArc.at(size, SunArc.t(day, m.minute), outer: false);
      final big = m.slot == focus;
      final r = big ? 14.0 : 11.0;
      switch (m.state) {
        case MomentState.done:
          canvas.drawCircle(c, r, Paint()..color = AdColors.vermilion);
          _tick(canvas, c, r * .55, AdColors.white);
        case MomentState.due:
          final breathe = .5 + .5 * math.sin(phase * 2 * math.pi / 2.4);
          canvas.drawCircle(c, r + 6 + 3 * breathe, Paint()..color = AdColors.vermilion.withValues(alpha: .14));
          canvas.drawCircle(c, r, Paint()..color = AdColors.white);
          canvas.drawCircle(
            c,
            r,
            Paint()
              ..color = AdColors.vermilion
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3,
          );
        case MomentState.later:
          canvas.drawCircle(c, r, Paint()..color = AdColors.white);
          canvas.drawCircle(
            c,
            r,
            Paint()
              ..color = AdColors.haldi
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3,
          );
        case MomentState.missed:
          canvas.drawCircle(c, r, Paint()..color = AdColors.white);
          canvas.drawCircle(
            c,
            r,
            Paint()
              ..color = AdColors.ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.4,
          );
          canvas.drawCircle(c, 2.6, Paint()..color = AdColors.ink);
        case MomentState.upcoming:
          canvas.drawCircle(c, r, Paint()..color = AdColors.white);
          canvas.drawCircle(
            c,
            r,
            Paint()
              ..color = AdColors.line
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
      }
    }
    // the katori: a small bowl at the bottom, holding today's taken doses as pills
    final base = Offset(size.width / 2, size.height - 12);
    final bowl = Path()
      ..moveTo(base.dx - 30, base.dy - 18)
      ..quadraticBezierTo(base.dx - 28, base.dy + 6, base.dx, base.dy + 6)
      ..quadraticBezierTo(base.dx + 28, base.dy + 6, base.dx + 30, base.dy - 18)
      ..close();
    canvas.drawPath(bowl, Paint()..color = AdColors.haldi.withValues(alpha: .22));
    canvas.drawPath(
      bowl,
      Paint()
        ..color = AdColors.haldi
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    final n = math.min(takenToday, 8);
    for (var i = 0; i < n; i++) {
      final row = i ~/ 4, col = i % 4;
      final p = Offset(base.dx - 15 + col * 10.0, base.dy - 6 - row * 7.0);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate((i.isEven ? 1 : -1) * .5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -2.6, 10, 5.2), const Radius.circular(2.6)),
        Paint()..color = i.isEven ? AdColors.vermilion : AdColors.white,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -2.6, 10, 5.2), const Radius.circular(2.6)),
        Paint()
          ..color = AdColors.vermilion
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      canvas.restore();
    }
  }

  void _tick(Canvas canvas, Offset c, double r, Color colour) {
    final p = Path()
      ..moveTo(c.dx - r, c.dy)
      ..lineTo(c.dx - r * .25, c.dy + r * .7)
      ..lineTo(c.dx + r, c.dy - r * .6);
    canvas.drawPath(
      p,
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.phase != phase ||
      old.takenToday != takenToday ||
      old.focus != focus ||
      old.day != day ||
      !listEquals([for (final m in old.moments) m.state], [for (final m in moments) m.state]);
}
