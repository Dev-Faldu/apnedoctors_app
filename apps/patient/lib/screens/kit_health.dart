// More of the frontend kit: the pieces medicines, records, Fam and her space are drawn with (porcelain/system/6c).
// The sun arc from board Medicines, the katori, values as the lab printed them, ranges as bands, two weeks of doses,
// a drawn QR, a countdown ring and the body map for injections. None of them judges: no verdict colours, no trend words.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'kit.dart';

// ---------------------------------------------------------------------------------------------------------- the arc

/// What a moment on the arc is now.
enum Bead { taken, next, later, open, missed }

/// One moment on the day's arc: where it sits (0 waking … 1 sleep), its time and its state.
class ArcMoment {
  const ArcMoment(this.at, this.time, this.state);
  final double at;
  final String time;
  final Bead state;
}

/// Board Medicines: one arc from waking to sleep, painted peach up to now and dotted after it, the moments as beads
/// with their times, the a riding the arc at now.
class DayArc extends StatelessWidget {
  const DayArc({
    super.key,
    this.moments = const [
      ArcMoment(.12, '8:00', Bead.taken),
      ArcMoment(.5, '2:00', Bead.next),
      ArcMoment(.86, '9:00', Bead.open),
    ],
    this.now = .36,
    this.wake = 'Wake 7:00',
    this.sleep = 'Sleep 11:30',
    this.height = 170,
    this.showA = true,
  });

  final List<ArcMoment> moments;
  final double now;
  final String wake;
  final String sleep;
  final double height;
  final bool showA;

  static Offset at(Size s, double t) {
    final a = math.pi * (1 - t);
    final rx = s.width / 2 - 26;
    final ry = s.height - 34;
    return Offset(s.width / 2 + rx * math.cos(a), s.height - 8 - ry * math.sin(a));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: height,
            child: LayoutBuilder(
              builder: (context, box) {
                final size = Size(box.maxWidth, height);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(child: CustomPaint(painter: _DayArcPainter(c, now))),
                    for (final m in moments) ...[
                      Positioned(left: at(size, m.at).dx - 13, top: at(size, m.at).dy - 13, child: BeadDot(m.state)),
                      Positioned(
                        left: at(size, m.at).dx - 32,
                        top: at(size, m.at).dy + (m.at > .3 && m.at < .7 ? -42 : 16),
                        width: 64,
                        child: Txt.caption(m.time, center: true, color: c.ink, tabular: true),
                      ),
                    ],
                    if (showA)
                      Positioned(
                        left: at(size, now).dx - 22,
                        top: at(size, now).dy - 22,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: c.card,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.peachPrint, width: 3),
                          ),
                          alignment: Alignment.center,
                          child: const AMark(size: 26),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          Container(height: 1, color: c.hairline),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Txt.caption(wake)),
              Expanded(
                child: Align(alignment: Alignment.centerRight, child: Txt.caption(sleep)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayArcPainter extends CustomPainter {
  _DayArcPainter(this.c, this.now);
  final PorcelainColors c;
  final double now;

  @override
  void paint(Canvas canvas, Size size) {
    final done = Path();
    for (var i = 0; i <= 80; i++) {
      final t = now * i / 80;
      final o = DayArc.at(size, t);
      i == 0 ? done.moveTo(o.dx, o.dy) : done.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      done,
      Paint()
        ..color = c.peachPrint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    final dot = Paint()..color = c.hairlineStrong;
    for (var t = now + .03; t <= 1; t += .028) {
      canvas.drawCircle(DayArc.at(size, t), 1.6, dot);
    }
  }

  @override
  bool shouldRepaint(_DayArcPainter old) => old.now != now;
}

/// A moment's bead: taken (mint with a check), next (ink ring and dot), later (lilac ring), still open (a plain ring),
/// not taken by someone you look out for (a warning ring).
class BeadDot extends StatelessWidget {
  const BeadDot(this.state, {super.key, this.size = 26});

  final Bead state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final (fill, ring, width) = switch (state) {
      Bead.taken => (c.mint, c.mint, 0.0),
      Bead.next => (c.card, c.ink, 2.5),
      Bead.later => (c.card, c.lilacPrint, 3.0),
      Bead.open => (c.card, c.hairlineStrong, 2.0),
      Bead.missed => (c.card, c.warningDeep, 3.0),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: width == 0 ? null : Border.all(color: ring, width: width),
      ),
      alignment: Alignment.center,
      child: switch (state) {
        Bead.taken => RisoIcon(RisoGlyph.check, size: size * .55, color: c.mintDeep),
        Bead.next => Container(
          width: size * .3,
          height: size * .3,
          decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
        ),
        _ => null,
      },
    );
  }
}

/// The katori: a small bowl in riso (ink line, mint print offset) holding today's taken doses.
class Katori extends StatelessWidget {
  const Katori({super.key, this.width = 64, this.pills = 2});

  final double width;
  final int pills;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size(width, width * .62), painter: _KatoriPainter(Porcelain.of(context).colors, pills)),
  );
}

class _KatoriPainter extends CustomPainter {
  _KatoriPainter(this.c, this.pills);
  final PorcelainColors c;
  final int pills;

  @override
  void paint(Canvas canvas, Size s) {
    final ink = Paint()
      ..color = c.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final rim = s.height * .38;
    final bowl = Path()
      ..moveTo(2, rim)
      ..quadraticBezierTo(s.width / 2, s.height * 1.32, s.width - 2, rim)
      ..close();
    canvas.save();
    canvas.translate(3, 3);
    canvas.drawPath(bowl, Paint()..color = c.mint);
    canvas.restore();
    for (var i = 0; i < pills; i++) {
      final cx = s.width * (.36 + .28 * i);
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, rim - 4), width: s.width * .22, height: s.height * .24),
        const Radius.circular(20),
      );
      canvas.drawRRect(r, Paint()..color = c.card);
      canvas.drawRRect(r, ink);
    }
    canvas.drawPath(bowl, ink);
    canvas.drawLine(Offset(s.width * .38, s.height - 1), Offset(s.width * .62, s.height - 1), ink);
  }

  @override
  bool shouldRepaint(_KatoriPainter old) => old.pills != pills;
}

// -------------------------------------------------------------------------------------------------- values as printed

/// One value as the lab printed it: the name, the value with its unit, the lab's own range and mark. Never our words.
/// [waiting] shows a lilac "With Dr Mehta" instead of the value (the release rule).
class LabValue extends StatelessWidget {
  const LabValue(this.name, this.value, {super.key, this.range, this.mark, this.waiting});

  final String name;
  final String value;
  final String? range;
  final String? mark;
  final String? waiting;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt.row(name),
        const SizedBox(height: 4),
        if (waiting case final w?)
          Align(
            alignment: Alignment.centerLeft,
            child: StatePill(w, tone: Tone.waiting),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Txt.title(value, tabular: true),
              if (mark case final m?) Txt.label('Lab marked $m', muted: true),
            ],
          ),
        if (range case final r?) ...[const SizedBox(height: 2), Txt.caption('Lab’s range $r')],
      ],
    ),
  );
}

/// Values in one white card, a hairline between them.
class ValueCard extends StatelessWidget {
  const ValueCard(this.values, {super.key});

  final List<Widget> values;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < values.length; i++) ...[if (i > 0) Container(height: 1, color: c.hairline), values[i]],
        ],
      ),
    );
  }
}

/// Values over time as ink dots, each over its own range as a soft band (ranges differ between labs and devices).
/// No verdict, no trend words, no judging colours.
class RangeDots extends StatelessWidget {
  const RangeDots(
    this.points, {
    super.key,
    required this.min,
    required this.max,
    this.labels = const [],
    this.values = const [],
    this.height = 150,
    this.lower,
  });

  /// (value, the range's low, its high) in one unit; a low equal to its high draws no band (no range printed).
  final List<(double, double, double)> points;

  /// A second number for each point, drawn as a hollow dot joined to the first (blood pressure's bottom number).
  final List<double>? lower;
  final double min;
  final double max;
  final List<String> labels;
  final List<String> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget row(List<String> words, {bool ink = false}) => Row(
      children: [
        for (final w in words)
          Expanded(
            child: SizedBox(
              height: 22,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ink ? Txt.label(w, tabular: true, bold: true) : Txt.caption(w),
              ),
            ),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: height,
            child: CustomPaint(painter: _RangePainter(c, points, min, max, lower)),
          ),
        ),
        const SizedBox(height: 6),
        if (values.isNotEmpty) row(values, ink: true),
        if (labels.isNotEmpty) row(labels),
      ],
    );
  }
}

class _RangePainter extends CustomPainter {
  _RangePainter(this.c, this.points, this.min, this.max, this.lower);
  final PorcelainColors c;
  final List<(double, double, double)> points;
  final double min;
  final double max;
  final List<double>? lower;

  double _y(Size s, double v) => s.height - 8 - (v - min) / (max - min) * (s.height - 16);

  @override
  void paint(Canvas canvas, Size size) {
    final n = points.length;
    for (var i = 0; i < n; i++) {
      final (v, lo, hi) = points[i];
      final x = size.width * (i + .5) / n;
      if (hi > lo) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTRB(x - 14, _y(size, hi), x + 14, _y(size, lo)), const Radius.circular(8)),
          Paint()..color = c.stack1,
        );
      }
      if (lower case final l? when i < l.length) {
        final y2 = _y(size, l[i]);
        canvas.drawLine(
          Offset(x, _y(size, v)),
          Offset(x, y2),
          Paint()
            ..color = c.ink
            ..strokeWidth = 2,
        );
        canvas.drawCircle(Offset(x, y2), 7, Paint()..color = c.card);
        canvas.drawCircle(
          Offset(x, y2),
          5,
          Paint()
            ..color = c.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      canvas.drawCircle(Offset(x, _y(size, v)), 7, Paint()..color = c.card);
      canvas.drawCircle(Offset(x, _y(size, v)), 6, Paint()..color = c.ink);
    }
  }

  @override
  bool shouldRepaint(_RangePainter old) => old.points != points || old.lower != lower;
}

// ---------------------------------------------------------------------------------------------------- two weeks

/// Two weeks of doses, exactly as they were: one row per moment, fourteen beads. 1 taken, 2 taken late, 3 skipped,
/// 0 not marked. Numbers and beads only; no judging words.
/// Two weeks of doses, a row per moment: 1 taken, 2 taken late, 3 skipped, 0 not marked, -1 nothing due that day.
class DoseGrid extends StatelessWidget {
  const DoseGrid(this.rows, {super.key});

  final List<(String, List<int>)> rows;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget bead(int s, double d) => Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (s) {
          1 => c.ink,
          3 => c.lilacPrint,
          -1 => const Color(0x00000000),
          _ => c.card,
        },
        border: switch (s) {
          2 => Border.all(color: c.ink, width: 2),
          0 => Border.all(color: c.hairlineStrong, width: 1.5),
          _ => null,
        },
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, beads) in rows) ...[
          Txt.label(label, muted: true),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, box) {
              final d = math.min(16.0, (box.maxWidth - 13 * 4) / 14);
              return ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [for (final s in beads) bead(s, d)],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
        ],
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final (s, w) in const [(1, 'Taken'), (2, 'Taken late'), (3, 'Skipped'), (0, 'Not marked')])
              Row(mainAxisSize: MainAxisSize.min, children: [bead(s, 12), const SizedBox(width: 6), Txt.caption(w)]),
          ],
        ),
      ],
    );
  }
}

/// Beads in a line, wrapping: the forty weeks, the weeks after a birth, a course's doses.
class BeadLine extends StatelessWidget {
  const BeadLine({super.key, required this.count, this.filled = 0, this.today, this.fill, this.size = 12});

  final int count;
  final int filled;
  final int? today;
  final Color? fill;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return ExcludeSemantics(
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < count; i++)
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < filled ? (fill ?? c.ink) : c.card,
                border: i == today
                    ? Border.all(color: c.ink, width: 2)
                    : (i < filled ? null : Border.all(color: c.hairlineStrong, width: 1.5)),
              ),
            ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------------------------------------------- drawings

/// A QR drawn for the screen (the real one comes from a signed, expiring link).
class QrArt extends StatelessWidget {
  const QrArt({super.key, this.size = 200, this.seed = 7});

  final double size;
  final int seed;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'QR code',
    child: Center(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _QrPainter(Porcelain.of(context).colors.ink, seed)),
      ),
    ),
  );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.ink, this.seed);
  final Color ink;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 25;
    final m = size.width / n;
    final p = Paint()..color = ink;
    var x = seed * 2654435761 % 4294967296;
    bool finder(int i, int j) => (i < 8 && j < 8) || (i < 8 && j >= n - 8) || (i >= n - 8 && j < 8);
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        x = (x * 1103515245 + 12345) % 2147483648;
        if (!finder(i, j) && x % 7 < 3) canvas.drawRect(Rect.fromLTWH(j * m, i * m, m, m), p);
      }
    }
    for (final (i, j) in const [(0, 0), (0, n - 7), (n - 7, 0)]) {
      final o = Offset(j * m, i * m);
      canvas.drawRect(o & Size(7 * m, 7 * m), p);
      canvas.drawRect(o + Offset(m, m) & Size(5 * m, 5 * m), Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawRect(o + Offset(2 * m, 2 * m) & Size(3 * m, 3 * m), p);
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => false;
}

/// A ring counting down: the ink stroke draws down as time passes; what's inside sits in the middle.
class CountdownRing extends StatelessWidget {
  const CountdownRing({super.key, required this.left, this.size = 220, this.child, this.running});

  /// 1 full … 0 done.
  final double left;
  final double size;
  final Widget? child;

  /// What's left as it runs down (1 … 0), painted from it at paint time, never a rebuild (MD8); wins over [left].
  final Animation<double>? running;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(painter: _CountPainter(Porcelain.of(context).colors, left, running)),
            ),
          ),
        ),
        // the words always inside the ring, shrinking at large text rather than spilling out
        if (child != null)
          SizedBox.square(
            dimension: size * .7,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(width: size * .7, child: child),
            ),
          ),
      ],
    ),
  );
}

class _CountPainter extends CustomPainter {
  _CountPainter(this.c, this._left, this.running) : super(repaint: running);
  final PorcelainColors c;
  final double _left;
  final Animation<double>? running;

  double get left => running?.value ?? _left;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 8);
    final base = Paint()
      ..color = c.hairline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8;
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * left,
      false,
      base
        ..color = c.ink
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_CountPainter old) => old._left != _left || old.running != running || old.c != c;
}

/// A body outline in riso (ink line, a peach print offset) with injection sites as beads: done ones faint, the last
/// one ink, the suggested next with a soft halo.
class BodyMap extends StatelessWidget {
  const BodyMap({super.key, required this.sites, this.last, this.next, this.height = 300, this.pulse});

  /// Sites as fractions of the drawing (x, y).
  final List<Offset> sites;
  final int? last;
  final int? next;
  final double height;

  /// The suggested next site's soft pulse (0 … 1, repeating), painted at paint time on its own layer; none with
  /// reduced motion (6c MD9).
  final Animation<double>? pulse;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      child: RepaintBoundary(
        child: CustomPaint(painter: _BodyPainter(Porcelain.of(context).colors, sites, last, next, pulse)),
      ),
    ),
  );
}

class _BodyPainter extends CustomPainter {
  _BodyPainter(this.c, this.sites, this.last, this.next, this.pulse) : super(repaint: pulse);
  final PorcelainColors c;
  final List<Offset> sites;
  final int? last;
  final int? next;
  final Animation<double>? pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final w = h * .5;
    final ox = (size.width - w) / 2;
    Offset p(double x, double y) => Offset(ox + x * w, y * h);
    final body = Path()
      ..addOval(Rect.fromCenter(center: p(.5, .08), width: w * .26, height: h * .13))
      ..moveTo(p(.3, .2).dx, p(.3, .2).dy)
      ..quadraticBezierTo(p(.5, .16).dx, p(.5, .16).dy, p(.7, .2).dx, p(.7, .2).dy)
      ..lineTo(p(.86, .5).dx, p(.86, .5).dy)
      ..lineTo(p(.78, .52).dx, p(.78, .52).dy)
      ..lineTo(p(.68, .32).dx, p(.68, .32).dy)
      ..lineTo(p(.68, .56).dx, p(.68, .56).dy)
      ..lineTo(p(.64, .97).dx, p(.64, .97).dy)
      ..lineTo(p(.53, .97).dx, p(.53, .97).dy)
      ..lineTo(p(.5, .62).dx, p(.5, .62).dy)
      ..lineTo(p(.47, .97).dx, p(.47, .97).dy)
      ..lineTo(p(.36, .97).dx, p(.36, .97).dy)
      ..lineTo(p(.32, .56).dx, p(.32, .56).dy)
      ..lineTo(p(.32, .32).dx, p(.32, .32).dy)
      ..lineTo(p(.22, .52).dx, p(.22, .52).dy)
      ..lineTo(p(.14, .5).dx, p(.14, .5).dy)
      ..close();
    canvas.save();
    canvas.translate(4, 4);
    canvas.drawPath(body, Paint()..color = c.peach);
    canvas.restore();
    canvas.drawPath(
      body,
      Paint()
        ..color = c.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < sites.length; i++) {
      final o = p(sites[i].dx, sites[i].dy);
      if (i == next) {
        // a soft breath outward and back, or the still halo
        final t = pulse == null ? .5 : math.sin(pulse!.value * math.pi);
        canvas.drawCircle(o, 12 + 6 * t, Paint()..color = c.peachPrint.withValues(alpha: .45 - .2 * t));
      }
      canvas.drawCircle(o, 7, Paint()..color = c.card);
      canvas.drawCircle(
        o,
        6,
        Paint()
          ..color = i == last ? c.ink : (i == next ? c.peachPrint : c.hairlineStrong)
          ..style = i == last || i == next ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.last != last || old.next != next || old.pulse != pulse || old.c != c || old.sites != sites;
}
