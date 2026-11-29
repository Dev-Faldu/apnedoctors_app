import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import 'space.dart';

/// The paintings of each space, in Kalighat pop: bold ink outlines heavier on one side, one folk colour leading,
/// painted white dots. Each opens as [open] runs 0 → 1 and keeps a gentle life on [time]; still with [reduced].

/// The symbol of a space at [size]: a lotus (her), a peacock feather (his), a diya (your).
class SpaceSymbol extends StatelessWidget {
  const SpaceSymbol({
    super.key,
    required this.kind,
    required this.open,
    required this.time,
    this.size = 200,
    this.reduced = false,
    this.ring = true,
  });

  final SpaceKind kind;
  final Animation<double> open;
  final ValueListenable<double> time;
  final double size;
  final bool reduced;

  /// The soft disc and its ring of white dots behind the symbol.
  final bool ring;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: switch (kind) {
        SpaceKind.her => _LotusPainter(open, time, reduced, ring),
        SpaceKind.his => _FeatherPainter(open, time, reduced, ring),
        SpaceKind.your => _DiyaPainter(open, time, reduced, ring),
      },
    ),
  );
}

double _window(double v, double from, double span) => ((v - from) / span).clamp(0.0, 1.0);

abstract class _ArtPainter extends CustomPainter {
  _ArtPainter(this.open, this.time, this.reduced, this.ring)
    : super(repaint: reduced ? open : Listenable.merge([open, time]));
  final Animation<double> open;
  final ValueListenable<double> time;
  final bool reduced;
  final bool ring;

  double get t => reduced ? 0 : time.value;

  /// Strokes and dots scale with the painting, so a small lotus reads as a lotus, not as a knot of ink.
  double k = 1;
  void scaleFor(Size size) => k = (size.width / 200).clamp(.32, 1.3);

  /// The soft disc and its white dots, the dots arriving round the circle as [p] runs 0 → 1.
  void paintRing(Canvas canvas, Offset c, double r, Color tint, double p) {
    if (!ring || p <= 0) return;
    canvas.drawCircle(c, r, Paint()..color = tint.withValues(alpha: .28 * p));
    const n = 40;
    final shown = (n * p).ceil();
    for (var i = 0; i < shown; i++) {
      final a = -math.pi / 2 + i / n * 2 * math.pi;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * (r - 7 * k), 2.2 * k, Paint()..color = AdColors.white);
    }
  }

  Paint ink(double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(.7, w * k)
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..color = AdColors.ink;

  @override
  bool shouldRepaint(_ArtPainter old) => old.reduced != reduced || old.ring != ring;
}

class _LotusPainter extends _ArtPainter {
  _LotusPainter(super.open, super.time, super.reduced, super.ring);

  /// A petal from its base at the origin, pointing up, [len] long and [w] wide at its widest.
  Path _petal(double len, double w) => Path()
    ..moveTo(0, 0)
    ..cubicTo(w, -len * .22, w * .82, -len * .78, 0, -len)
    ..cubicTo(-w * .82, -len * .78, -w, -len * .22, 0, 0)
    ..close();

  void _ringOf(Canvas canvas, Offset c, int n, double turn, double len, double w, Color fill, double from, double v) {
    for (var i = 0; i < n; i++) {
      final p = Curves.easeOutBack.transform(_window(v, from + i * .045, .32));
      if (p <= 0) continue;
      final a = turn + i / n * 2 * math.pi + (1 - p) * .2;
      final path = _petal(len * p, w * (.6 + .4 * p));
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(a);
      canvas.drawPath(path, Paint()..color = fill);
      // Kalighat outline: thin all round, heavier down one side
      canvas.drawPath(path, ink(1.4));
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(w * p, -len * p * .22, w * .82 * p, -len * p * .78, 0, -len * p),
        ink(2.6),
      );
      // the midrib, faint
      canvas.drawLine(
        Offset.zero,
        Offset(0, -len * p * .72),
        Paint()
          ..strokeWidth = k
          ..color = AdColors.ink.withValues(alpha: .18),
      );
      canvas.restore();
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    scaleFor(size);
    final v = open.value;
    final r = size.width / 2;
    final c = Offset(r, r);
    paintRing(canvas, c, r, AdColors.pink, _window(v, .55, .45));
    final sway = math.sin(t * 2 * math.pi / 6.4) * .025;
    final breathe = 1 + math.sin(t * 2 * math.pi / 4.2) * .012;
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(sway)
      ..scale(breathe)
      ..translate(-c.dx, -c.dy);
    final petalLen = r * .8;
    _ringOf(canvas, c, 8, -math.pi / 2, petalLen, petalLen * .34, AdColors.heart, 0, v);
    _ringOf(canvas, c, 8, -math.pi / 2 + math.pi / 8, petalLen * .66, petalLen * .26, AdColors.pink, .3, v);
    final heart = Curves.easeOutBack.transform(_window(v, .5, .3));
    if (heart > 0) {
      canvas.drawCircle(c, r * .2 * heart, Paint()..color = AdColors.haldi);
      canvas.drawCircle(c, r * .2 * heart, ink(1.6));
      for (var i = 0; i < 8; i++) {
        final a = i / 8 * 2 * math.pi;
        canvas.drawCircle(
          c + Offset(math.cos(a), math.sin(a)) * r * .11 * heart,
          1.6 * heart * k,
          Paint()..color = AdColors.toranString,
        );
      }
    }
    canvas.restore();
  }
}

class _FeatherPainter extends _ArtPainter {
  _FeatherPainter(super.open, super.time, super.reduced, super.ring);

  @override
  void paint(Canvas canvas, Size size) {
    scaleFor(size);
    final v = open.value;
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    paintRing(canvas, c, s / 2, AdColors.indigo, _window(v, .55, .45));
    final sway = math.sin(t * 2 * math.pi / 5.6) * .04;
    final base = Offset(s * .3, s * .86);
    canvas
      ..save()
      ..translate(base.dx, base.dy)
      ..rotate(sway)
      ..translate(-base.dx, -base.dy);
    // the quill, a gentle curve up to the eye
    final tip = Offset(s * .66, s * .26);
    Offset on(double u) {
      final ctrl = Offset(s * .3, s * .42);
      final a = Offset.lerp(base, ctrl, u)!;
      final b = Offset.lerp(ctrl, tip, u)!;
      return Offset.lerp(a, b, u)!;
    }

    final grow = _window(v, 0, .45);
    // barbs, in pairs along the quill, growing out as it unfurls
    for (var i = 2; i < 22; i++) {
      final u = i / 22;
      final p = _window(grow, u * .6, .4);
      if (p <= 0) continue;
      final at = on(u), ahead = on(math.min(1.0, u + .02));
      final d = ahead - at;
      final n = Offset(-d.dy, d.dx) / d.distance;
      final len = s * .16 * math.sin(u * math.pi) * p;
      final barb = Paint()
        ..strokeWidth = 1.6 * k
        ..strokeCap = StrokeCap.round
        ..color = (i.isEven ? AdColors.green : AdColors.indigo).withValues(alpha: .9);
      canvas
        ..drawLine(at, at + n * len + d * 2, barb)
        ..drawLine(at, at - n * len + d * 2, barb);
    }
    final quill = Path()..moveTo(base.dx, base.dy);
    for (var i = 1; i <= 30; i++) {
      final p = on(grow * i / 30);
      quill.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(quill, ink(2.4));
    // the eye: green, then haldi, then indigo, an ink heart
    final eye = Curves.easeOutBack.transform(_window(v, .4, .4));
    if (eye > 0) {
      final rx = s * .15 * eye, ry = s * .19 * eye;
      for (final (k, color) in [(1.0, AdColors.green), (.74, AdColors.haldi), (.5, AdColors.indigo)]) {
        final rect = Rect.fromCenter(center: tip, width: rx * 2 * k, height: ry * 2 * k);
        canvas.drawOval(rect, Paint()..color = color);
      }
      canvas.drawOval(Rect.fromCenter(center: tip, width: rx * 2, height: ry * 2), ink(1.6));
      canvas.drawOval(
        Rect.fromCenter(center: tip + Offset(0, ry * .08), width: rx * .5, height: ry * .5),
        Paint()..color = AdColors.ink,
      );
    }
    canvas.restore();
  }
}

class _DiyaPainter extends _ArtPainter {
  _DiyaPainter(super.open, super.time, super.reduced, super.ring);

  @override
  void paint(Canvas canvas, Size size) {
    scaleFor(size);
    final v = open.value;
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    paintRing(canvas, c, s / 2, AdColors.haldi, _window(v, .55, .45));
    // the lamp: a clay bowl with a pinched spout, ink outlined
    final rise = Curves.easeOutCubic.transform(_window(v, 0, .4));
    final y0 = s * .66 + (1 - rise) * s * .08;
    final bowl = Path()
      ..moveTo(s * .22, y0)
      ..quadraticBezierTo(s * .5, y0 + s * .26, s * .78, y0)
      ..quadraticBezierTo(s * .7, y0 - s * .03, s * .62, y0 - s * .02)
      ..lineTo(s * .38, y0 - s * .02)
      ..quadraticBezierTo(s * .3, y0 - s * .03, s * .22, y0)
      ..close();
    canvas.drawPath(bowl, Paint()..color = AdColors.marigold.withValues(alpha: rise));
    canvas.drawPath(bowl, ink(1.8));
    // painted dots on the clay
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        Offset(s * (.36 + i * .07), y0 + s * .07),
        2,
        Paint()..color = AdColors.white.withValues(alpha: rise),
      );
    }
    // the flame: lit after the lamp settles, then it flickers
    final lit = Curves.easeOutBack.transform(_window(v, .35, .4));
    if (lit > 0) {
      final flicker = reduced ? 1.0 : 1 + math.sin(t * 2 * math.pi / .9) * .05 + math.sin(t * 2 * math.pi / 1.7) * .04;
      final fh = s * .26 * lit * flicker, fw = s * .1 * lit;
      final base = Offset(s * .5, y0 - s * .03);
      canvas.drawCircle(
        base - Offset(0, fh * .5),
        fh * .95,
        Paint()..color = AdColors.haldi.withValues(alpha: .22 * lit),
      );
      final flame = Path()
        ..moveTo(base.dx, base.dy)
        ..cubicTo(base.dx + fw, base.dy - fh * .2, base.dx + fw * .5, base.dy - fh * .7, base.dx, base.dy - fh)
        ..cubicTo(base.dx - fw * .5, base.dy - fh * .7, base.dx - fw, base.dy - fh * .2, base.dx, base.dy)
        ..close();
      canvas.drawPath(flame, Paint()..color = AdColors.haldi);
      canvas.drawPath(flame, ink(1.4));
      canvas.drawCircle(base - Offset(0, fh * .28), fw * .3, Paint()..color = AdColors.marigold);
    }
  }
}

/// A small lotus that blooms when [on] turns true (the gender step, beside "Woman"), and closes when it turns false.
class LotusBloom extends StatefulWidget {
  const LotusBloom({super.key, required this.on, this.size = 34});
  final bool on;
  final double size;

  @override
  State<LotusBloom> createState() => _LotusBloomState();
}

class _LotusBloomState extends State<LotusBloom> with TickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: widget.on ? 1 : 0,
  );
  final _time = ValueNotifier<double>(0);
  late final _ticker = createTicker((e) => _time.value = e.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced && _ticker.isActive) _ticker.stop();
    if (!reduced && !_ticker.isActive) _ticker.start();
  }

  @override
  void didUpdateWidget(LotusBloom old) {
    super.didUpdateWidget(old);
    if (widget.on == old.on) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _open.value = widget.on ? 1 : 0;
    } else if (widget.on) {
      _open.forward(from: 0);
    } else {
      _open.reverse();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _open.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SpaceSymbol(
    kind: SpaceKind.her,
    open: _open,
    time: _time,
    size: widget.size,
    reduced: MediaQuery.disableAnimationsOf(context),
    ring: false,
  );
}

/// The icons of a space's promises, each alive on [time]: the space's own symbol, a lock that settles, a stethoscope
/// that swings. Decorative: the words say it.
enum PromiseMark { symbol, lock, doctor }

class SpacePromiseIcon extends StatelessWidget {
  const SpacePromiseIcon({super.key, required this.mark, required this.kind, required this.time, this.reduced = false});
  final PromiseMark mark;
  final SpaceKind kind;
  final ValueListenable<double> time;
  final bool reduced;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: AdColors.paper, borderRadius: BorderRadius.all(Radius.circular(14))),
      child: mark == PromiseMark.symbol
          ? SpaceSymbol(kind: kind, open: kAlwaysCompleteAnimation, time: time, size: 34, reduced: reduced, ring: false)
          : CustomPaint(size: const Size.square(26), painter: _MarkPainter(mark, time, reduced)),
    ),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.mark, this.time, this.reduced) : super(repaint: reduced ? null : time);
  final PromiseMark mark;
  final ValueListenable<double> time;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final t = reduced ? 0.0 : time.value;
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AdColors.ink;
    if (mark == PromiseMark.lock) {
      // the shackle lifts a little and clicks shut, every few seconds
      final lift = reduced ? 0.0 : math.max(0.0, math.sin(t * 2 * math.pi / 3.6)) * 1.4;
      canvas.drawPath(
        Path()
          ..moveTo(7.5, 11 - lift)
          ..lineTo(7.5, 8 - lift)
          ..arcToPoint(Offset(16.5, 8 - lift), radius: const Radius.circular(4.5))
          ..lineTo(16.5, 11 - lift),
        ink,
      );
      final body = RRect.fromRectAndRadius(const Rect.fromLTWH(5, 11, 14, 10), const Radius.circular(2.5));
      canvas
        ..drawRRect(body, Paint()..color = AdColors.vermilion)
        ..drawRRect(body, ink)
        ..drawCircle(const Offset(12, 15.5), 1.5, Paint()..color = AdColors.white);
    } else {
      // a stethoscope, its chest piece swinging gently
      final swing = reduced ? 0.0 : math.sin(t * 2 * math.pi / 2.8) * .12;
      canvas.drawPath(
        Path()
          ..moveTo(6, 3)
          ..lineTo(6, 9)
          ..quadraticBezierTo(6, 14, 11, 14)
          ..quadraticBezierTo(16, 14, 16, 9)
          ..lineTo(16, 3),
        ink,
      );
      canvas
        ..save()
        ..translate(11, 14)
        ..rotate(swing);
      canvas
        ..drawLine(Offset.zero, const Offset(0, 4), ink)
        ..drawCircle(const Offset(0, 7.5), 3.2, Paint()..color = AdColors.haldi)
        ..drawCircle(const Offset(0, 7.5), 3.2, ink)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.mark != mark || old.reduced != reduced;
}
