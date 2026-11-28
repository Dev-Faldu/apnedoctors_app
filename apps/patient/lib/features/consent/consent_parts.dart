import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';

/// The drawn pieces of "your health, your rules." Reference: docs/design/kalighat-pop/G06Consent/ (a reference, not a
/// spec).

/// Which promise an icon belongs to.
enum Promise { keep, see, control }

/// A promise's icon, alive on the screen's [time] (seconds): the heart on the file beats, the eye blinks and glances,
/// the clock's hand goes round ("any time"). Still with reduced motion. Decorative: the words say it.
class PromiseIcon extends StatelessWidget {
  const PromiseIcon({super.key, required this.promise, required this.time, this.reduced = false});
  final Promise promise;
  final ValueListenable<double> time;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: AdColors.paper, borderRadius: BorderRadius.all(Radius.circular(14))),
        child: CustomPaint(size: const Size.square(26), painter: _PromisePainter(promise, time, reduced)),
      ),
    );
  }
}

class _PromisePainter extends CustomPainter {
  _PromisePainter(this.promise, this.time, this.reduced) : super(repaint: reduced ? null : time);
  final Promise promise;
  final ValueListenable<double> time;
  final bool reduced;

  static final _ink = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = AdColors.ink;
  static final _red = Paint()..color = AdColors.vermilion;

  @override
  void paint(Canvas canvas, Size size) {
    final t = reduced ? 0.0 : time.value;
    canvas.scale(size.width / 24);
    switch (promise) {
      case Promise.keep:
        canvas.drawPath(
          Path()
            ..moveTo(5, 3.5)
            ..lineTo(15, 3.5)
            ..lineTo(19, 7.5)
            ..lineTo(19, 20.5)
            ..lineTo(5, 20.5)
            ..close()
            ..moveTo(15, 3.5)
            ..lineTo(15, 7.5)
            ..lineTo(19, 7.5),
          _ink,
        );
        // a heartbeat: two quick beats, then rest (1.8 s)
        final p = (t % 1.8) / 1.8;
        final beat = p < .12
            ? math.sin(p / .12 * math.pi) * .16
            : (p > .18 && p < .3 ? math.sin((p - .18) / .12 * math.pi) * .1 : 0.0);
        canvas.save();
        canvas.translate(12, 13.6);
        canvas.scale(1 + beat);
        canvas.translate(-12, -13.6);
        canvas.drawPath(
          Path()
            ..moveTo(12, 16.8)
            ..cubicTo(8.6, 14.8, 8.6, 12.6, 8.6, 12.6)
            ..cubicTo(8.6, 10.4, 11, 9.9, 12, 11.5)
            ..cubicTo(13, 9.9, 15.4, 10.4, 15.4, 12.6)
            ..cubicTo(15.4, 12.6, 15.4, 14.8, 12, 16.8)
            ..close(),
          _red,
        );
        canvas.restore();
      case Promise.see:
        // a blink every 4.2 s, and a slow glance left and right
        final b = (t % 4.2) / 4.2;
        final lid = b > .94 ? 1 - math.sin((b - .94) / .06 * math.pi) * .9 : 1.0;
        final look = reduced ? 0.0 : math.sin(t * 2 * math.pi / 5.5) * 1.3;
        canvas.save();
        canvas.translate(12, 12);
        canvas.scale(1, lid);
        canvas.translate(-12, -12);
        canvas.drawPath(
          Path()
            ..moveTo(2.5, 12)
            ..quadraticBezierTo(12, 2.5, 21.5, 12)
            ..quadraticBezierTo(12, 21.5, 2.5, 12)
            ..close(),
          _ink,
        );
        canvas.drawCircle(Offset(12 + look, 12), 3.2, _red);
        canvas.restore();
      case Promise.control:
        canvas.drawLine(const Offset(4, 6.5), const Offset(20, 6.5), _ink);
        canvas.drawLine(const Offset(4, 12), const Offset(13, 12), _ink);
        canvas.drawLine(const Offset(4, 17.5), const Offset(10.5, 17.5), _ink);
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = AdColors.vermilion;
        canvas.drawCircle(const Offset(18, 16.5), 3.8, ring);
        // the hand goes round once every 8 s: any time
        final a = -math.pi / 2 + (t % 8) / 8 * 2 * math.pi;
        canvas.drawLine(
          const Offset(18, 16.5),
          Offset(18 + math.cos(a) * 2.4, 16.5 + math.sin(a) * 2.4),
          ring..strokeWidth = 1.8,
        );
    }
  }

  @override
  bool shouldRepaint(_PromisePainter old) => old.promise != promise || old.reduced != reduced;
}

/// An on/off switch in the app's own hand: off is a warm grey track, on is ink with a small vermilion dot in the paper
/// knob. A soft tick when flipped. Screen readers hear a toggle with its [label].
class KpSwitch extends StatelessWidget {
  const KpSwitch({super.key, required this.value, required this.onChanged, required this.label});
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final d = reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 240);
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      label: label,
      excludeSemantics: true,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onChanged!(!value);
              },
        // 48 px tall to touch, 52 × 32 to see
        child: SizedBox(
          width: 56,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: d,
              width: 52,
              height: 32,
              decoration: BoxDecoration(
                color: value ? AdColors.ink : AdColors.placeholder,
                borderRadius: const BorderRadius.all(Radius.circular(16)),
              ),
              child: AnimatedAlign(
                duration: d,
                curve: value ? const Cubic(.3, 1.4, .5, 1) : Curves.easeOutCubic,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AdColors.white,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Color(0x401A1410), blurRadius: 3, offset: Offset(0, 1))],
                    ),
                    child: AnimatedScale(
                      duration: d,
                      scale: value ? 1 : 0,
                      child: const SizedBox.square(
                        dimension: 8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: AdColors.vermilion, shape: BoxShape.circle),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The seal (mohar) the a becomes when you agree: a vermilion disc, a paper ring, "YOUR HEALTH · YOUR RULES ·
/// APNEDOCTORS" painted round it, a dotted inner ring, and the a's happy face in the middle.
class MoharSeal extends StatelessWidget {
  const MoharSeal({super.key, this.size = 92});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Sealed: your health, your rules',
      child: CustomPaint(size: Size.square(size), painter: const _SealPainter()),
    );
  }
}

class _SealPainter extends CustomPainter {
  const _SealPainter();

  static const _ring = 'YOUR HEALTH · YOUR RULES · APNEDOCTORS · ';

  @override
  void paint(Canvas canvas, Size size) {
    // drawn in a 120 × 120 box, as on the board
    canvas.scale(size.width / 120);
    const c = Offset(60, 60);
    canvas.drawCircle(c, 56, Paint()..color = AdColors.vermilion.withValues(alpha: .96));
    final paper = Paint()
      ..style = PaintingStyle.stroke
      ..color = AdColors.paper;
    canvas.drawCircle(c, 51, paper..strokeWidth = 2);
    // the dotted inner ring
    final dot = Paint()..color = AdColors.paper;
    for (var i = 0; i < 34; i++) {
      final a = i / 34 * 2 * math.pi;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * 31, .9, dot);
    }
    // the words, round the ring, as large as fits once round
    const r = 41.0;
    final base = anek(size: 11, weight: 800, width: 108, letterSpacing: 1.6, color: AdColors.paper);
    final glyphs = [
      for (final ch in _ring.characters)
        TextPainter(
          text: TextSpan(text: ch, style: base),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final total = glyphs.fold<double>(0, (s, g) => s + g.width);
    final k = math.min(1.0, 2 * math.pi * r * .98 / total);
    var at = -math.pi * .98; // from the left, over the top
    for (final g in glyphs) {
      final w = g.width * k;
      final mid = at + w / 2 / r;
      canvas.save();
      canvas.translate(c.dx + math.cos(mid) * r, c.dy + math.sin(mid) * r);
      canvas.rotate(mid + math.pi / 2);
      canvas.scale(k);
      g.paint(canvas, Offset(-g.width / 2, -g.height / 2));
      canvas.restore();
      at += w / r;
      g.dispose();
    }
    // the a's happy face, in paper
    canvas.save();
    canvas.translate(60, 61);
    canvas.scale(.16);
    final face = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = AdColors.paper;
    canvas.drawCircle(Offset.zero, 45, face..strokeWidth = 18);
    canvas.drawPath(
      Path()
        ..moveTo(45, -44)
        ..lineTo(45, 26)
        ..quadraticBezierTo(45, 46, 64, 46),
      face,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-26, -4)
        ..quadraticBezierTo(-16, -16, -6, -4)
        ..moveTo(6, -4)
        ..quadraticBezierTo(16, -16, 26, -4),
      face..strokeWidth = 9,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SealPainter old) => false;
}

/// Where the seal will land: a dashed circle, like an uninked stamp, saying what will happen there ([text]).
class SealSpot extends StatelessWidget {
  const SealSpot({super.key, this.size = 92, this.text = ''});
  final double size;
  final String text;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: const _SpotPainter(),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: MediaQuery.withNoTextScaling(
            child: Text(text, textAlign: TextAlign.center, style: KpType.sealSpot),
          ),
        ),
      ),
    );
  }
}

class _SpotPainter extends CustomPainter {
  const _SpotPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 * .86;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = AdColors.fieldBorder;
    const n = 30;
    for (var i = 0; i < n; i++) {
      final a0 = i / n * 2 * math.pi, a1 = a0 + .55 / n * 2 * math.pi;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a0, a1 - a0, false, p);
    }
  }

  @override
  bool shouldRepaint(_SpotPainter old) => false;
}

/// The ring of ink that spreads from the seal as it lands, fading as it goes ([t] 0 → 1).
class InkRipple extends CustomPainter {
  InkRipple(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = size.center(Offset.zero);
    final e = Curves.easeOutCubic.transform(t);
    canvas.drawCircle(
      c,
      size.width / 2 * (.9 + .9 * e),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * (1 - e) + .5
        ..color = AdColors.vermilion.withValues(alpha: .45 * (1 - e)),
    );
  }

  @override
  bool shouldRepaint(InkRipple old) => old.t != t;
}
